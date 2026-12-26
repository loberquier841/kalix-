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

  const OnboardingPage({super.key, required this.onComplete});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  static const _gold = Color(0xFFC5A059);
  static const _goldLight = Color(0xFFE5C07B);
  static const int _totalSteps = 5;

  /// À incrémenter quand des questions sont ajoutées : seuls les profils
  /// restés sur un ancien numéro auront à voir les nouvelles.
  static const int version = 1;

  final _pages = PageController();
  final _name = TextEditingController();
  final _balance = TextEditingController();
  final _salary = TextEditingController();
  final _budget = TextEditingController();
  final _pin = TextEditingController();
  int _payDay = 1;
  int _step = 0;
  final Set<String> _priorities = {'understand-money', 'control-spending'};
  bool _saving = false;
  String? _error;

  static const _priorityOptions = <String, (IconData, String)>{
    'understand-money': (Icons.pie_chart_rounded, 'Comprendre où part mon argent'),
    'control-spending': (Icons.speed_rounded, 'Moins dépenser au quotidien'),
    'save': (Icons.savings_rounded, 'Mettre de côté pour un projet'),
    'prepare-expenses': (Icons.event_rounded, 'Voir venir les grosses dépenses'),
    'manage-debt': (Icons.credit_score_rounded, 'Gérer un crédit ou une dette'),
    'family-visibility': (Icons.group_rounded, 'Suivre le budget du foyer'),
  };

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

  String? _validate() {
    String? check(TextEditingController c, String what, {bool negative = false}) {
      if (c.text.trim().isEmpty) return null;
      final cents = OnboardingSetup.parseCents(c.text);
      if (cents == null || (!negative && cents < 0)) {
        return '$what : écris juste un nombre, par exemple 1250,50.';
      }
      return null;
    }

    return switch (_step) {
      1 => check(_balance, 'Solde', negative: true),
      2 => check(_salary, 'Salaire') ?? check(_budget, 'Plafond'),
      3 => _priorities.isEmpty ? 'Choisis au moins une réponse.' : null,
      4 => _pin.text.isEmpty || SecurityService.isValidPin(_pin.text)
          ? null
          : 'Le PIN fait 4 à 8 chiffres. Tu peux aussi laisser vide.',
      _ => null,
    };
  }

  void _next() {
    FocusScope.of(context).unfocus();
    final error = _validate();
    setState(() => _error = error);
    if (error != null) return;
    if (_step < _totalSteps - 1) {
      _pages.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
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

      if (_pin.text.isNotEmpty) {
        final security = SecurityService();
        // Questionnaire relancé : un PIN existant n'est jamais remplacé ici.
        if (!await security.hasPin()) await security.setPin(_pin.text);
      }

      final now = DateTime.now().toUtc().toIso8601String();
      await UserProfileService.saveProfile(UserProfile(
        createdAt: now,
        updatedAt: now,
        completedAt: now,
        answers: {
          'onboardingVersion': version,
          'firstName': _name.text.trim(),
          'householdMode': 'personal',
          'incomePattern': 'regular',
          'budgetExperience': 'starting',
          'priorities': _priorities.toList(),
          'wantedFeatures': ['transactions', 'budgets', 'savings-goals'],
          'notificationPreference': 'balanced',
        },
        dashboard: {
          'visibleCards': OnboardingPage.recommendedCards(_priorities).toList(),
          'compact': false,
        },
      ));
      if (!mounted) return;
      widget.onComplete();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible d’enregistrer pour le moment. Réessaie. ($e)';
        _saving = false;
      });
    }
  }

  /// Nouvel appareil : se connecter et récupérer la sauvegarde.
  Future<void> _haveAccount() async {
    await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const CloudAccountPage()));
    final profile = await UserProfileService.getProfile();
    if (profile != null && mounted) widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0C),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Image.asset('assets/kalix_prism.png',
                              width: 34, height: 34, excludeFromSemantics: true),
                          const SizedBox(width: 10),
                          const Text('KALIX',
                              style: TextStyle(
                                  color: _goldLight,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 3)),
                          const Spacer(),
                          Text('${_step + 1} / $_totalSteps',
                              style: TextStyle(
                                  color: Colors.grey.shade500, fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (_step + 1) / _totalSteps,
                          backgroundColor: Colors.white10,
                          color: _gold,
                          minHeight: 5,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (s) => setState(() => _step = s),
                    children: [
                      _welcome(),
                      _account(),
                      _month(),
                      _goals(),
                      _protect(),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(_error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.redAccent, fontSize: 13)),
                  ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    children: [
                      if (_step > 0)
                        TextButton.icon(
                          onPressed: _saving ? null : _back,
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Retour'),
                          style: TextButton.styleFrom(
                              foregroundColor: Colors.white70),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _saving ? null : _next,
                        style: FilledButton.styleFrom(
                          backgroundColor: _gold,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 28, vertical: 16),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.black))
                            : Text(
                                _step == _totalSteps - 1
                                    ? 'C’est parti'
                                    : 'Continuer',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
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
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.2)),
          const SizedBox(height: 10),
          Text(subtitle,
              style: TextStyle(
                  color: Colors.grey.shade400, fontSize: 15, height: 1.45)),
          const SizedBox(height: 28),
          ...children,
        ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, IconData icon,
      {bool money = true}) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color));
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 18),
      cursorColor: _gold,
      textCapitalization:
          money ? TextCapitalization.none : TextCapitalization.words,
      keyboardType: money
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : TextInputType.name,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey.shade400),
        floatingLabelStyle: const TextStyle(color: _goldLight),
        prefixIcon: Icon(icon, color: _gold),
        suffixText: money ? '€' : null,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        enabledBorder: border(Colors.white12),
        focusedBorder: border(_gold),
      ),
    );
  }

  Widget _promise(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            Icon(icon, color: _gold, size: 20),
            const SizedBox(width: 12),
            Expanded(
                child: Text(text,
                    style: TextStyle(
                        color: Colors.grey.shade300, fontSize: 14))),
          ],
        ),
      );

  Widget _welcome() => _stepBody(
        'Salut 👋\nOn prépare ton KALIX.',
        'Une minute, et ton budget est déjà en place. Tu pourras tout changer après.',
        [
          _field(_name, 'Ton prénom (facultatif)', Icons.person_rounded,
              money: false),
          const SizedBox(height: 14),
          _promise(Icons.lock_rounded, 'Tes données restent sur cet appareil'),
          _promise(Icons.security_rounded, 'Montants et libellés chiffrés'),
          _promise(Icons.visibility_off_rounded, 'Ni pub, ni traceur'),
          if (PlatformInfo.isWeb) ...[
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _haveAccount,
              icon: const Icon(Icons.cloud_download_rounded),
              label: const Text('J’ai déjà un compte KALIX'),
            ),
          ],
        ],
      );

  Widget _account() => _stepBody(
        'Tu as combien sur ton compte aujourd’hui ?',
        'KALIX partira de là pour calculer ton solde. Un à-peu-près suffit, et tu peux laisser vide.',
        [_field(_balance, 'Solde actuel', Icons.account_balance_rounded)],
      );

  Widget _month() => _stepBody(
        'Et un mois normal ?',
        'Ton salaire sera ajouté tout seul chaque mois, et KALIX te préviendra si tu approches de ton plafond. Les deux sont facultatifs.',
        [
          _field(_salary, 'Ce que tu touches par mois', Icons.payments_rounded),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: _payDay,
            dropdownColor: const Color(0xFF17171B),
            style: const TextStyle(color: Colors.white, fontSize: 16),
            decoration: InputDecoration(
              labelText: 'Le combien du mois ?',
              labelStyle: TextStyle(color: Colors.grey.shade400),
              prefixIcon: const Icon(Icons.event_rounded, color: _gold),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Colors.white12)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _gold)),
            ),
            items: [
              for (var day = 1; day <= 28; day++)
                DropdownMenuItem(value: day, child: Text('Le $day')),
            ],
            onChanged: (day) => setState(() => _payDay = day ?? 1),
          ),
          const SizedBox(height: 28),
          _field(_budget, 'Maximum à dépenser par mois', Icons.speed_rounded),
        ],
      );

  Widget _protect() => _stepBody(
        'Protège ton KALIX',
        'Les deux sont facultatifs et se changent à tout moment.',
        [
          TextField(
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: SecurityService.maxPinLength,
            style: const TextStyle(color: Colors.white, fontSize: 18),
            decoration: InputDecoration(
              labelText: 'Code PIN (4 à 8 chiffres)',
              labelStyle: TextStyle(color: Colors.grey.shade400),
              counterText: '',
              prefixIcon: const Icon(Icons.pin_rounded, color: _gold),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Colors.white12)),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _gold)),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Apparence', style: TextStyle(color: Colors.white)),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: AppearanceService.instance,
            builder: (context, _) => Wrap(spacing: 8, children: [
              for (final (mode, label) in const [
                (ThemeMode.system, 'Comme l’appareil'),
                (ThemeMode.light, 'Clair'),
                (ThemeMode.dark, 'Sombre'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: AppearanceService.instance.themeMode == mode,
                  onSelected: (_) =>
                      AppearanceService.instance.setThemeMode(mode),
                ),
            ]),
          ),
        ],
      );

  Widget _goals() => _stepBody(
        'Tu veux quoi en premier ?',
        'Ça choisit ce que tu verras sur ton accueil.',
        [
          for (final entry in _priorityOptions.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: _priorities.contains(entry.key)
                    ? _gold.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.04),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                      color: _priorities.contains(entry.key)
                          ? _gold
                          : Colors.white10),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(entry.value.$1, color: _gold),
                  title: Text(entry.value.$2,
                      style: const TextStyle(color: Colors.white)),
                  trailing: _priorities.contains(entry.key)
                      ? const Icon(Icons.check_circle_rounded, color: _goldLight)
                      : null,
                  onTap: () => setState(() {
                    if (!_priorities.remove(entry.key)) {
                      _priorities.add(entry.key);
                    }
                    _error = null;
                  }),
                ),
              ),
            ),
        ],
      );
}
