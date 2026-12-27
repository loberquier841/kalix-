import '../widgets/budget_modes.dart';
import '../ui/user_error.dart';
import '../services/security_service.dart';
import '../services/appearance_service.dart';
import 'package:flutter/material.dart';

import '../core/platform_info.dart';
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import '../models/user_profile.dart';
import '../services/account_service.dart';
import '../services/app_scope.dart';
import '../services/budget_service.dart';
import '../services/database_service.dart';
import '../services/user_profile_service.dart';
import 'cloud_account_page.dart';
import 'backups_page.dart';
import 'bank_provider_page.dart';
import 'import_csv_page.dart';
import '../models/money.dart';
import '../services/ai_provider.dart';
import '../theme/tena_theme.dart';
import '../widgets/accent_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ce que la personne a répondu au questionnaire et qui configure l'app.
/// Tout est facultatif : une réponse absente ne crée rien.
class OnboardingSetup {
  final int? balanceCents;
  final int? salaryCents;
  final int payDay;
  final int? monthlyBudgetCents;

  const OnboardingSetup({
    this.balanceCents,
    this.salaryCents,
    this.payDay = 1,
    this.monthlyBudgetCents,
  });

  /// Lit un montant saisi à la française (« 1 250,50 »).
  static int? parseCents(String input) {
    final clean = input.replaceAll(RegExp(r'[\s€]'), '').replaceAll(',', '.');
    if (clean.isEmpty) return null;
    final value = double.tryParse(clean);
    if (value == null || !value.isFinite) return null;
    return (value * 100).round();
  }

  /// Applique les réponses. Rejouable sans doublon (identifiant fixe pour le
  /// salaire) et ne remplace jamais un solde ou un budget déjà en place.
  Future<void> apply({required String userId, DateTime? today}) async {
    final db = DatabaseService.instance;
    final balance = balanceCents;
    if (balance != null) {
      final accounts = await AccountService.getAccounts(userId: userId);
      if (accounts.isNotEmpty) {
        final main = accounts.firstWhere(
          (a) => a.id == AccountService.defaultAccountId,
          orElse: () => accounts.first,
        );
        final empty = (await db.getTransactions(userId: userId)).isEmpty;
        if (empty && main.initialBalanceCents == 0) {
          await AccountService.update(
            main.copyWith(initialBalanceCents: balance),
            userId: userId,
          );
        }
      }
    }

    final budget = monthlyBudgetCents;
    if (budget != null &&
        budget > 0 &&
        await BudgetService.getGlobalBudget(userId: userId) <= 0) {
      await BudgetService.setGlobalBudget(budget / 100, userId: userId);
    }

    final salary = salaryCents;
    if (salary != null && salary > 0) {
      const id = 'onboarding_salary';
      final existing =
          await db.getRecurringTransactions(includeDeleted: true, userId: userId);
      if (existing.any((r) => r.id == id)) return;
      final now = today ?? DateTime.now();
      // Prochaine paie à venir : aucune opération n'est créée dans le passé.
      var next = DateTime(now.year, now.month, payDay);
      if (!next.isAfter(DateTime(now.year, now.month, now.day))) {
        next = DateTime(now.year, now.month + 1, payDay);
      }
      await db.insertRecurringTransaction(
        RecurringTransaction(
          id: id,
          name: 'Salaire',
          amountCents: salary,
          category: 'Salaire',
          type: TransactionType.income,
          frequency: RecurrenceFrequency.monthly,
          dayOfMonth: payDay,
          startDate: next,
          nextGenerationDate: next,
          userId: userId,
          createdAt: now,
          updatedAt: now,
        ),
        userId: userId,
      );
    }
  }
}

/// Questionnaire de premier démarrage. Chaque question sert à quelque chose :
/// prénom (accueil), solde (compte principal), salaire (récurrence), plafond
/// (budget du mois), priorités (cartes du tableau de bord).
class OnboardingPage extends StatefulWidget {
  final VoidCallback onComplete;

  /// Cartes du tableau de bord proposées d'après les objectifs choisis ;
  /// modifiables ensuite dans le profil.
  static Set<String> recommendedCards(Set<String> priorities) {
    const byPriority = <String, List<String>>{
      'understand-money': ['spending'],
      'control-spending': ['spending', 'alerts'],
      'save': ['goals'],
      'prepare-expenses': ['forecast', 'alerts'],
      'manage-debt': ['forecast', 'alerts'],
      'family-visibility': ['spending', 'goals'],
    };
    return {
      'recent-transactions',
      for (final priority in priorities) ...?byPriority[priority],
    };
  }

  /// À incrémenter quand des étapes sont ajoutées : seuls les profils restés
  /// sur un ancien numéro les verront, et uniquement celles-là.
  static const int version = 3;

  /// Modules proposés selon l'usage ; tout reste modifiable ensuite.
  static Set<String> modulesFor(String usage) => {
        for (final m in AppearanceService.optionalModules)
          if (!(m == 'Pro' && usage != 'pro') &&
              !(m == 'Famille' && usage != 'family'))
            m
      };

  /// Version déjà remplie par le profil ; 0 pour un compte nouveau.
  final int sinceVersion;

  const OnboardingPage(
      {super.key, required this.onComplete, this.sinceVersion = 0});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  /// Étapes, avec la version du questionnaire qui les a introduites.
  late final List<String> _steps = [
    for (final (id, addedIn) in const [
      ('welcome', 1),
      ('settings', 2),
      ('theme', 2),
      ('modules', 3),
      ('accounts', 1),
      ('summary', 3),
    ])
      if (addedIn > widget.sinceVersion) id,
  ];

  final _pages = PageController();
  final _name = TextEditingController();
  final _balance = TextEditingController();
  final _salary = TextEditingController();
  final _budget = TextEditingController();
  final _pin = TextEditingController();
  final _appearance = AppearanceService.instance;
  int _payDay = 1;
  int _step = 0;
  String? _goal;

  /// Modules cochés ; `null` tant que la personne n'a rien changé.
  Set<String>? _modules;
  String? _usage;
  bool _biometric = false;
  bool _usePassword = false;
  bool _canBiometric = false;
  bool _remoteAi = false;
  bool _saving = false;
  String? _error;

  bool get _firstRun => widget.sinceVersion == 0;

  static const _goals = <String, (String, Set<String>)>{
    'track': ('Suivi des dépenses', {'understand-money', 'control-spending'}),
    'save': ('Épargne', {'save'}),
    'family': ('Budget familial', {'family-visibility'}),
    'other': ('Autre', {'understand-money'}),
  };

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  /// Propose les réglages du système ; « vert » pour un compte nouveau.
  Future<void> _prefill() async {
    if (_firstRun) {
      final country =
          WidgetsBinding.instance.platformDispatcher.locale.countryCode;
      await _appearance.setCurrency(
          const {'US': 'USD', 'GB': 'GBP', 'CH': 'CHF'}[country] ?? 'EUR');
      await _appearance.setSundayFirst(country == 'US');
      await _appearance.setSimple(true);
      if (_appearance.accent == null) {
        await _appearance.setThemeMode(ThemeMode.system);
        await _appearance.setAccent(AccentPicker.colors['Vert']);
      }
    }
    final can = await SecurityService().canUseBiometrics();
    if (mounted) setState(() => _canBiometric = can);
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    _balance.dispose();
    _salary.dispose();
    _budget.dispose();
    _pin.dispose();
    super.dispose();
  }

  bool get _secretOk => _usePassword
      ? SecurityService.isValidPassword(_pin.text)
      : SecurityService.isValidPin(_pin.text);

  String? _validate() {
    String? check(TextEditingController c, String what, {bool negative = false}) {
      if (c.text.trim().isEmpty) return null;
      final cents = OnboardingSetup.parseCents(c.text);
      if (cents == null || (!negative && cents < 0)) {
        return '$what : écris juste un nombre, par exemple 1250,50.';
      }
      return null;
    }

    return switch (_steps[_step]) {
      'settings' => _pin.text.isEmpty || _secretOk
          ? null
          : _usePassword
              ? '10 caractères au moins, avec majuscule, minuscule et chiffre.'
              : 'Le PIN fait 4 à 8 chiffres. Tu peux aussi laisser vide.',
      'accounts' => check(_balance, 'Solde', negative: true) ??
          check(_salary, 'Salaire') ??
          check(_budget, 'Plafond'),
      _ => null,
    };
  }

  void _next() {
    FocusScope.of(context).unfocus();
    final error = _validate();
    setState(() => _error = error);
    if (error != null) return;
    if (_step < _steps.length - 1) {
      _pages.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  /// Passe l'étape en cours sans rien retenir de ce qu'elle contient.
  void _skip() {
    switch (_steps[_step]) {
      case 'welcome':
        _name.clear();
      case 'settings':
        _pin.clear();
        _biometric = false;
        _goal = null;
        _remoteAi = false;
      case 'modules':
        _modules = null;
        _usage = null;
    }
    _next();
  }

  void _back() {
    setState(() => _error = null);
    _pages.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    try {
      final userId = AppScope.activeUserId;
      await OnboardingSetup(
        balanceCents: OnboardingSetup.parseCents(_balance.text),
        salaryCents: OnboardingSetup.parseCents(_salary.text),
        payDay: _payDay,
        monthlyBudgetCents: OnboardingSetup.parseCents(_budget.text),
      ).apply(userId: userId);
      if (_modules != null) await _appearance.chooseModules(_modules!);

      if (_pin.text.isNotEmpty) {
        final security = SecurityService();
        // Questionnaire relancé : un PIN existant n'est jamais remplacé ici.
        if (!await security.hasPin()) await security.setPin(_pin.text);
        if (_biometric) await security.setBiometricsEnabled(true);
      }
      if (_remoteAi) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(AiProviderFactory.prefConsent, true);
      }

      // Les réponses déjà données sont conservées.
      final old = await UserProfileService.getProfile();
      final now = DateTime.now().toUtc().toIso8601String();
      final priorities = _goal == null ? null : _goals[_goal]!.$2;
      final name = _name.text.trim();
      await UserProfileService.saveProfile(UserProfile(
        createdAt: old?.createdAt ?? now,
        updatedAt: now,
        completedAt: now,
        answers: {
          'householdMode': 'personal',
          'incomePattern': 'regular',
          'budgetExperience': 'starting',
          'priorities': ['understand-money'],
          'wantedFeatures': ['transactions', 'budgets', 'savings-goals'],
          'notificationPreference': 'balanced',
          'firstName': '',
          ...?old?.answers,
          if (name.isNotEmpty) 'firstName': name,
          if (priorities != null) 'priorities': priorities.toList(),
          if (_usage != null) 'householdMode': _usage!,
          'onboardingVersion': OnboardingPage.version,
        },
        dashboard: {
          'compact': false,
          ...?old?.dashboard,
          if (priorities != null || old == null)
            'visibleCards': OnboardingPage.recommendedCards(
                    priorities ?? const {'understand-money'})
                .toList(),
        },
      ));
      if (!mounted) return;
      widget.onComplete();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible d’enregistrer pour le moment. Réessaie. (${userError(e)})';
        _saving = false;
      });
    }
  }

  Future<void> _open(Widget page) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));

  /// Nouvel appareil : se connecter ou restaurer une sauvegarde.
  Future<void> _haveAccount(Widget page) async {
    await _open(page);
    final profile = await UserProfileService.getProfile();
    if (profile != null && mounted) widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_step];
    final colors = Theme.of(context).colorScheme;
    final last = _step == _steps.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 12, 0),
                  child: Row(children: [
                    for (var i = 0; i < _steps.length; i++)
                      Container(
                        width: i == _step ? 22 : 8,
                        height: 8,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: i <= _step
                              ? TenaColors.gold
                              : colors.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    if (step != 'theme' && step != 'accounts')
                      TextButton(
                          onPressed: _saving ? null : _skip,
                          child: const Text('Passer')),
                  ]),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (s) => setState(() => _step = s),
                    children: [
                      for (final id in _steps)
                        switch (id) {
                          'welcome' => _welcome(),
                          'settings' => _settings(),
                          'theme' => _theme(),
                          'modules' => _modulesStep(),
                          'summary' => _summary(),
                          _ => _accounts(),
                        },
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(_error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.error, fontSize: 13)),
                  ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(children: [
                    if (_step > 0)
                      TextButton.icon(
                        onPressed: _saving ? null : _back,
                        icon: const Icon(Icons.arrow_back_rounded, size: 18),
                        label: const Text('Retour'),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _saving ? null : _next,
                      style: FilledButton.styleFrom(
                          backgroundColor: TenaColors.gold,
                          foregroundColor: Colors.black),
                      child: Text(!last
                          ? 'Suivant'
                          : step == 'accounts'
                              ? 'Plus tard'
                              : 'C’est parti'),
                    ),
                  ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBody(String title, String subtitle, List<Widget> children) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.2)),
          const SizedBox(height: 10),
          Text(subtitle,
              style: const TextStyle(fontSize: 15, height: 1.45)),
          const SizedBox(height: 28),
          ...children,
        ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, IconData icon,
          {bool money = true}) =>
      TextField(
        controller: controller,
        textCapitalization:
            money ? TextCapitalization.none : TextCapitalization.words,
        keyboardType: money
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : TextInputType.name,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: TenaColors.gold),
          suffixText: money ? Money.symbol : null,
          border: const OutlineInputBorder(),
        ),
      );

  Widget _block(String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  Widget _welcome() => _stepBody(
        'Bienvenue sur Kalix',
        'Avant de commencer, dis-nous comment t’appeler.',
        [
          Center(
              child: Image.asset('assets/kalix_prism.png',
                  width: 72, height: 72, excludeFromSemantics: true)),
          const SizedBox(height: 20),
          _field(_name, 'Prénom (facultatif)', Icons.person_rounded,
              money: false),
          if (_firstRun) ...[
            const SizedBox(height: 24),
            const Text('J’ai déjà un compte', textAlign: TextAlign.center),
            TextButton.icon(
              onPressed: () => _haveAccount(const CloudAccountPage()),
              icon: const Icon(Icons.cloud_download_rounded),
              label: const Text('Me connecter à mon compte KALIX'),
            ),
            if (!PlatformInfo.isWeb)
              TextButton.icon(
                onPressed: () => _haveAccount(const BackupsPage()),
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Restaurer une sauvegarde'),
              ),
          ],
        ],
      );

  Widget _settings() => _stepBody(
        'Quelques réglages rapides',
        'Tout est modifiable plus tard — rien n’est figé.',
        [
          _block('Sécurité'),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('PIN')),
              ButtonSegment(value: true, label: Text('Mot de passe')),
            ],
            selected: {_usePassword},
            onSelectionChanged: (v) => setState(() {
              _usePassword = v.single;
              _biometric = false;
              _error = null;
              _pin.clear();
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            key: ValueKey(_usePassword),
            controller: _pin,
            obscureText: true,
            keyboardType: _usePassword
                ? TextInputType.visiblePassword
                : TextInputType.number,
            maxLength: _usePassword
                ? SecurityService.maxSecretLength
                : SecurityService.maxPinLength,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _usePassword
                  ? 'Mot de passe recommandé (10 caractères+)'
                  : 'Code PIN (4 à 8 chiffres)',
              helperText: _usePassword && _secretOk
                  ? 'Solidité : ${SecurityService.passwordStrength(_pin.text)}'
                  : 'Demandé à chaque ouverture. Activable à tout moment '
                      'dans Sécurité.',
              helperMaxLines: 2,
              counterText: '',
              border: const OutlineInputBorder(),
            ),
          ),
          if (_canBiometric)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Activer Face ID / l’empreinte'),
              subtitle: const Text('Le code reste la solution de secours.'),
              value: _biometric,
              onChanged: _secretOk
                  ? (on) async {
                      final ok = !on ||
                          await SecurityService().authenticateBiometric();
                      if (mounted && ok) setState(() => _biometric = on);
                    }
                  : null,
            ),
          _block('Devise et dates'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in const ['EUR', 'CHF', 'USD', 'GBP'])
              ChoiceChip(
                label: Text(c),
                selected: _appearance.currency == c,
                onSelected: (_) async {
                  await _appearance.setCurrency(c);
                  if (mounted) setState(() {});
                },
              ),
            for (final (id, label) in const [
              ('fr', 'JJ/MM/AAAA'),
              ('iso', 'AAAA-MM-JJ'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _appearance.dateFormat == id,
                onSelected: (_) async {
                  await _appearance.setDateFormat(id);
                  if (mounted) setState(() {});
                },
              ),
            FilterChip(
              label: const Text('Semaine dès dimanche'),
              selected: _appearance.sundayFirst,
              onSelected: (v) async {
                await _appearance.setSundayFirst(v);
                if (mounted) setState(() {});
              },
            ),
          ]),
          _block('Objectif principal'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in _goals.entries)
              ChoiceChip(
                label: Text(e.value.$1),
                selected: _goal == e.key,
                onSelected: (on) => setState(() => _goal = on ? e.key : null),
              ),
          ]),
          _block('Façon de suivre le budget'),
          const BudgetModeSelector(),
          _block('Niveau d’utilisation'),
          Wrap(spacing: 8, children: [
            for (final (simple, label) in const [
              (true, 'Simple'),
              (false, 'Avancé'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _appearance.simple == simple,
                onSelected: (_) async {
                  await _appearance.setSimple(simple);
                  if (mounted) setState(() {});
                },
              ),
          ]),
          _block('Assistant IA local'),
          const Text('Ses analyses se font sur l’appareil et n’en sortent pas.'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('J’accepte aussi l’IA distante, si je la configure'),
            value: _remoteAi,
            onChanged: (v) => setState(() => _remoteAi = v ?? false),
          ),
        ],
      );

  Widget _theme() => ListenableBuilder(
        listenable: _appearance,
        builder: (context, _) => _stepBody(
          'Personnalise ton Kalix',
          'Choisis l’apparence de l’app. Tout reste modifiable plus tard '
              'dans Préférences.',
          [
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Appareil')),
                ButtonSegment(value: ThemeMode.light, label: Text('Clair')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Sombre')),
              ],
              selected: {_appearance.themeMode},
              onSelectionChanged: (v) => _appearance.setThemeMode(v.single),
            ),
            const SizedBox(height: 20),
            const AccentPicker(),
            const SizedBox(height: 24),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Aperçu (exemple, pas tes données)'),
                      Text('1 234,56 ${Money.symbol}',
                          style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: TenaColors.gold)),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: () {},
                        style: FilledButton.styleFrom(
                            backgroundColor: TenaColors.gold,
                            foregroundColor: Colors.black),
                        child: const Text('Ajouter une dépense'),
                      ),
                    ]),
              ),
            ),
          ],
        ),
      );

  Widget _modulesStep() => _stepBody(
        'Choisis tes modules',
        'Garde seulement ce qui t’intéresse. L’accueil, les opérations et les '
            'réglages restent toujours là. Modifiable dans Préférences.',
        [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'personal', label: Text('Pour moi')),
              ButtonSegment(value: 'family', label: Text('En famille')),
              ButtonSegment(value: 'pro', label: Text('Indépendant')),
            ],
            selected: {_usage ?? 'personal'},
            onSelectionChanged: (v) => setState(() {
              _usage = v.first;
              _modules = OnboardingPage.modulesFor(v.first);
            }),
          ),
          for (final module in AppearanceService.optionalModules)
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(module),
              value: _modules?.contains(module) ?? _appearance.isShown(module),
              onChanged: (on) => setState(() {
                _modules ??= {
                  for (final m in AppearanceService.optionalModules)
                    if (_appearance.isShown(m)) m
                };
                on ? _modules!.add(module) : _modules!.remove(module);
              }),
            ),
        ],
      );

  /// Récapitulatif avant d'enregistrer : les réponses, puis ce qui sera fait
  /// sans intervention.
  Widget _summary() {
    String money(TextEditingController c) =>
        c.text.trim().isEmpty ? 'non renseigné' : '${c.text.trim()} $_symbol';
    final modules = _modules;
    final answers = <(String, String)>[
      if (_name.text.trim().isNotEmpty) ('Prénom', _name.text.trim()),
      (
        'Sécurité',
        _pin.text.isEmpty
            ? 'sans code pour l’instant'
            : '${_usePassword ? 'mot de passe' : 'code PIN'}'
                '${_biometric ? ' et biométrie' : ''}'
      ),
      ('Devise', _appearance.currency),
      if (_goal != null) ('Objectif', _goals[_goal]!.$1),
      (
        'Budget',
        budgetModes[_appearance.budgetMode]?.$1 ?? _appearance.budgetMode
      ),
      ('Niveau', _appearance.simple ? 'simple' : 'avancé'),
      if (modules != null) ('Modules choisis', modules.join(', ')),
      ('Solde actuel', money(_balance)),
      ('Revenu par mois', money(_salary)),
      ('Maximum par mois', money(_budget)),
    ];
    return _stepBody(
      'Tout est prêt',
      'Voici le résumé. Tu peux revenir en arrière pour changer une réponse.',
      [
        for (final (label, value) in answers)
          ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(label),
              subtitle: Text(value)),
        _block('KALIX s’en occupe ensuite'),
        for (final line in const [
          'Les opérations sont rangées dans des catégories.',
          'Après deux mois, des budgets sont proposés à partir de tes dépenses.',
          'Chaque mois, un résumé s’affiche.',
          'Une banque connectée se met à jour à l’ouverture.',
          'Une copie de secours est faite régulièrement sur cet appareil.',
        ])
          Padding(
              padding: const EdgeInsets.only(bottom: 6), child: Text(line)),
      ],
    );
  }

  String get _symbol => const {'USD': r'$', 'GBP': '£', 'CHF': 'CHF'}
          [_appearance.currency] ??
      '€';

  Widget _accounts() => _stepBody(
        'Ajoute tes comptes',
        'Trois façons de commencer : connecter ta banque, importer un '
            'historique, ou plus tard.',
        [
          FilledButton.icon(
            onPressed: () => _open(const BankProviderPage()),
            icon: const Icon(Icons.account_balance_rounded),
            label: const Text('Connecter ma banque'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _open(const ImportCsvPage()),
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('Importer un fichier'),
          ),
          const SizedBox(height: 10),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Ou saisir à la main (facultatif)'),
            children: [
              const SizedBox(height: 8),
              _field(_balance, 'Solde actuel', Icons.account_balance_rounded),
              const SizedBox(height: 12),
              _field(_salary, 'Revenu par mois', Icons.payments_rounded),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _payDay,
                decoration: const InputDecoration(
                    labelText: 'Le combien du mois ?',
                    border: OutlineInputBorder()),
                items: [
                  for (var day = 1; day <= 28; day++)
                    DropdownMenuItem(value: day, child: Text('Le $day')),
                ],
                onChanged: (day) => setState(() => _payDay = day ?? 1),
              ),
              const SizedBox(height: 12),
              _field(_budget, 'Maximum à dépenser par mois', Icons.speed_rounded),
            ],
          ),
        ],
      );
}
