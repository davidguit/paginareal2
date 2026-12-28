import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Atajos del lienzo; no actúan mientras se escribe en un campo.
class EditorShortcuts extends StatelessWidget {
  const EditorShortcuts(
      {super.key,
      required this.focus,
      required this.actions,
      required this.child});
  final FocusNode focus;
  final Map<ShortcutActivator, VoidCallback> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
        focusNode: focus,
        autofocus: true,
        onKeyEvent: (_, event) {
          final typing = FocusManager.instance.primaryFocus?.context
                  ?.findAncestorStateOfType<EditableTextState>() !=
              null;
          if (typing) return KeyEventResult.ignored;
          for (final a in actions.entries) {
            if (a.key.accepts(event, HardwareKeyboard.instance)) {
              a.value();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: child,
      );
}
