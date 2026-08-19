import 'package:flutter/material.dart';

/// A centralized snackbar utility that can be called from anywhere in the app.
/// Usage example:
///   SnackbarScreen.show(context, message: 'Hello!');
///   SnackbarScreen.showSuccess(context, message: 'Notifications enabled!');
///   SnackbarScreen.showError(context, message: 'Permission denied');
///   SnackbarScreen.showInfo(context, message: 'Notifications already enabled');
class SnackbarScreen {
  SnackbarScreen._();

  static const double _defaultBorderRadius = 22.0;

  /// Show a snackbar with full customization.
  static void show(
      BuildContext context, {
        required String message,
        Color backgroundColor = Colors.grey,
        Color textColor = Colors.white,
        Duration duration = const Duration(seconds: 3),
        SnackBarBehavior behavior = SnackBarBehavior.floating,
        EdgeInsetsGeometry? margin,
        EdgeInsetsGeometry? padding,
        double? elevation,
        double borderRadius = _defaultBorderRadius,
        DismissDirection dismissDirection = DismissDirection.horizontal,
        SnackBarAction? action,
      }) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: textColor),
        ),

        backgroundColor: backgroundColor,
        duration: duration,
        behavior: behavior,
        margin: margin ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        elevation: elevation ?? 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        dismissDirection: dismissDirection,
        action: action,
      ),
    );
  }

  /// Show a green success snackbar with rounded corners.
  static void showSuccess(
      BuildContext context, {
        required String message,
        Duration duration = const Duration(seconds: 3),
        double borderRadius = _defaultBorderRadius,
      }) {
    show(
      context,
      message: message,
      backgroundColor: Colors.green,
      textColor: Colors.white,
      duration: duration,
      borderRadius: borderRadius,
    );
  }

  /// Show a red error snackbar with rounded corners.
  static void showError(
      BuildContext context, {
        required String message,
        Duration duration = const Duration(seconds: 4),
        double borderRadius = _defaultBorderRadius,
      }) {
    show(
      context,
      message: message,
      backgroundColor: Colors.red,
      textColor: Colors.white,
      duration: duration,
      borderRadius: borderRadius,
    );
  }

  /// Show a purple info snackbar with rounded corners.
  static void showInfo(
      BuildContext context, {
        required String message,
        Duration duration = const Duration(seconds: 3),
        double borderRadius = _defaultBorderRadius,
      }) {
    show(
      context,
      message: message,
      backgroundColor: Colors.purple,
      textColor: Colors.white,
      duration: duration,
      borderRadius: borderRadius,
    );
  }
}
