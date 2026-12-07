import 'package:flutter/material.dart';

/// Диалог подтверждения выхода из активной партии по кнопке «Назад».
Future<bool> showConfirmExitDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Выйти из партии?'),
      content: const Text(
        'Текущая игра будет завершена, а соединение со столом — закрыто.',
      ),
      actions: <Widget>[
        OutlinedButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Остаться'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Выйти'),
        ),
      ],
    ),
  );
  return result ?? false;
}
