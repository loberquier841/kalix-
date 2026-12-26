/// Autorisations propres à un profil (KALIX-F00951–01000).
///
/// **Pas encore utilisé, volontairement** : tous les profils d'un appareil
/// appartiennent à la même personne et ont tous les droits. Ce modèle servira
/// le jour où un profil pourra être confié à quelqu'un d'autre ; il faudra
/// alors le contrôler dans les services, pas seulement masquer des boutons.
class ProfilePermissions {
  const ProfilePermissions({
    this.bankAccess = true,
    this.editBudgets = true,
    this.exportData = true,
    this.deleteData = true,
  });

  final bool bankAccess;
  final bool editBudgets;
  final bool exportData;
  final bool deleteData;

  Map<String, dynamic> toJson() => {
        'bankAccess': bankAccess,
        'editBudgets': editBudgets,
        'exportData': exportData,
        'deleteData': deleteData,
      };

  /// Une autorisation absente ou illisible est refusée.
  factory ProfilePermissions.fromJson(Map<String, dynamic> json) =>
      ProfilePermissions(
        bankAccess: json['bankAccess'] == true,
        editBudgets: json['editBudgets'] == true,
        exportData: json['exportData'] == true,
        deleteData: json['deleteData'] == true,
      );
}
