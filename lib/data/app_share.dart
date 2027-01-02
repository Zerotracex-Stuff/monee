import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/ui.dart';

/// Public landing page for Monee, including download links.
const String kMoneeWebsiteUrl = 'https://zerotracex-stuff.github.io/monee/';

/// Subject line for share targets that show one (email, notes, etc.).
const String kMoneeShareSubject = 'Monee — your UPI payments, recorded for you';

/// The blurb shared from Share Monee. Kept as a single readable story that
/// leads with Scan & Pay and stays intriguing to a friend receiving it.
String moneeShareMessage() {
  return 'POV: You just paid someone through UPI.\n'
      '\n'
      "But this time, you didn't have to open your expense tracker. You didn't have to enter the amount. You didn't even have to remember to record it.\n"
      '\n'
      'Monee takes care of the expense entry when your UPI app opens. 👀\n'
      '\n'
      "And that's just the beginning.\n"
      '\n'
      'Budgets. Bills. Savings goals. Spending insights.\n'
      '\n'
      'All in one app. Completely offline. Your data never leaves your phone.\n'
      '\n'
      'No ads. No sign-up. No subscriptions.\n'
      '\n'
      'Sounds useful? Try Monee. 💚\n'
      '\n'
      '👉 $kMoneeWebsiteUrl';
}

/// Test hook that replaces the native share sheet. Receives the exact message
/// and subject passed to the platform.
Future<void> Function(String text, String subject)? shareMoneeHandler;

/// Opens the system share sheet with [moneeShareMessage]. If no share target
/// is available, copies the message to the clipboard instead.
Future<bool> shareMoneeApp(BuildContext context) async {
  final text = moneeShareMessage();
  const subject = kMoneeShareSubject;
  try {
    final handler = shareMoneeHandler;
    if (handler != null) {
      await handler(text, subject);
    } else {
      await SharePlus.instance.share(ShareParams(text: text, subject: subject));
    }
    return true;
  } catch (_) {
    // Clipboard is best-effort; never keep the user waiting on it.
    unawaited(Clipboard.setData(ClipboardData(text: text)).catchError((_) {}));
    if (context.mounted) {
      showMoneeSnack(
        context,
        "Couldn't open the share sheet — message copied instead",
        error: true,
      );
    }
    return false;
  }
}
