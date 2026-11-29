import 'package:flutter/foundation.dart';

/// Tiny global state shared by the bottom-navigation shell and its tabs.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  static const int tabHome = 0;
  static const int tabLibrary = 1;
  static const int tabScan = 2;
  static const int tabHistory = 3;
  static const int tabProfile = 4;

  int _tab = tabHome;
  String _bodyArea = 'Face / Neck';
  String? _pendingSampleId;
  int _historyRevision = 0;

  int get tab => _tab;
  String get bodyArea => _bodyArea;
  int get historyRevision => _historyRevision;

  void goTab(int index) {
    if (index < tabHome || index > tabProfile || index == _tab) return;
    _tab = index;
    notifyListeners();
  }

  void setBodyArea(String area) {
    if (area == _bodyArea) return;
    _bodyArea = area;
    notifyListeners();
  }

  /// Library "Test This Condition" -> scanner preselects that demo sample.
  void requestSample(String conditionId) {
    _pendingSampleId = conditionId;
    notifyListeners();
  }

  /// Returns and clears a pending sample request.
  String? takePendingSample() {
    final id = _pendingSampleId;
    _pendingSampleId = null;
    return id;
  }

  /// Call after any insert/delete so Home & History reload from SQLite.
  void historyChanged() {
    _historyRevision++;
    notifyListeners();
  }
}
