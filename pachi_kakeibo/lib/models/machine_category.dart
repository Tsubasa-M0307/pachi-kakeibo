/// 機種の区分(パチンコ / スロット)
enum MachineCategory {
  pachinko,
  slot;

  String get label {
    switch (this) {
      case MachineCategory.pachinko:
        return 'パチンコ';
      case MachineCategory.slot:
        return 'スロット';
    }
  }

  static MachineCategory fromName(String name) {
    return MachineCategory.values.firstWhere(
      (e) => e.name == name,
      orElse: () => MachineCategory.pachinko,
    );
  }
}
