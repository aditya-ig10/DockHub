enum EditorMode {
  view,
  edit;

  bool get isView => this == EditorMode.view;
  bool get isEdit => this == EditorMode.edit;

  static EditorMode fromString(String? raw) {
    return raw == 'edit' ? EditorMode.edit : EditorMode.view;
  }
}
