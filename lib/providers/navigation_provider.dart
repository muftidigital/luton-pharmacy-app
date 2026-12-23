import 'package:flutter_riverpod/flutter_riverpod.dart';

class ActiveTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    if (index < 0 || index > 4) return;
    state = index;
  }
}

class SelectedCategoryNotifier extends Notifier<String> {
  @override
  String build() => 'All';

  void select(String category) {
    state = category;
  }
}

final activeTabProvider = NotifierProvider<ActiveTabNotifier, int>(
  ActiveTabNotifier.new,
);

final selectedCategoryProvider =
    NotifierProvider<SelectedCategoryNotifier, String>(
  SelectedCategoryNotifier.new,
);
