import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import 'app_language.dart';

export '../../l10n/app_localizations.dart';
export 'app_language.dart';

/// `context.l10n.homeGreeting(name)`: the texts in the app's language
/// (lib/l10n/app_tr.arb is the source, app_en.arb the English version).
/// A widget that reads it rebuilds when the language changes.
extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// The texts in [appLanguage], for code without a BuildContext: error
/// messages, validators, notification texts, the background isolate.
AppLocalizations get currentL10n => lookupAppLocalizations(appLanguage.locale);
