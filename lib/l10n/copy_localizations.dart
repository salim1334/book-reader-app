import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'copy_localizations_am.dart';
import 'copy_localizations_ar.dart';
import 'copy_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of CopyLocalizations
/// returned by `CopyLocalizations.of(context)`.
///
/// Applications need to include `CopyLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/copy_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: CopyLocalizations.localizationsDelegates,
///   supportedLocales: CopyLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the CopyLocalizations.supportedLocales
/// property.
abstract class CopyLocalizations {
  CopyLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static CopyLocalizations? of(BuildContext context) {
    return Localizations.of<CopyLocalizations>(context, CopyLocalizations);
  }

  static const LocalizationsDelegate<CopyLocalizations> delegate =
      _CopyLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('am'),
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @copyRichChapterOutline.
  ///
  /// In en, this message translates to:
  /// **'Chapter outline'**
  String get copyRichChapterOutline;

  /// No description provided for @copyRichNoHeadings.
  ///
  /// In en, this message translates to:
  /// **'No headings in this chapter'**
  String get copyRichNoHeadings;

  /// No description provided for @copyRichBlockNotes.
  ///
  /// In en, this message translates to:
  /// **'Block notes'**
  String get copyRichBlockNotes;

  /// No description provided for @copyRichPageNotes.
  ///
  /// In en, this message translates to:
  /// **'Page notes'**
  String get copyRichPageNotes;

  /// No description provided for @copyRichFootnote.
  ///
  /// In en, this message translates to:
  /// **'Footnote'**
  String get copyRichFootnote;

  /// No description provided for @copyRichClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get copyRichClose;

  /// No description provided for @copyRichLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open link.'**
  String get copyRichLinkFailed;

  /// No description provided for @copyRichImageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Image unavailable'**
  String get copyRichImageUnavailable;

  /// No description provided for @copyRichNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get copyRichNote;

  /// No description provided for @copyRichTip.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get copyRichTip;

  /// No description provided for @copyRichWarning.
  ///
  /// In en, this message translates to:
  /// **'Warning'**
  String get copyRichWarning;

  /// No description provided for @copyImageNoteType.
  ///
  /// In en, this message translates to:
  /// **'Image notes'**
  String get copyImageNoteType;

  /// No description provided for @copyLocalNote37.
  ///
  /// In en, this message translates to:
  /// **'Note deleted'**
  String get copyLocalNote37;

  /// No description provided for @copyNotePrivacyExtra0.
  ///
  /// In en, this message translates to:
  /// **'Note privacy'**
  String get copyNotePrivacyExtra0;

  /// No description provided for @copyNotePrivacyExtra1.
  ///
  /// In en, this message translates to:
  /// **'Notes are stored only on this device. Uninstalling or clearing app data can delete them.'**
  String get copyNotePrivacyExtra1;

  /// No description provided for @copyNotePrivacyExtra2.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get copyNotePrivacyExtra2;

  /// No description provided for @copyNotePrivacyExtra3.
  ///
  /// In en, this message translates to:
  /// **'Text direction'**
  String get copyNotePrivacyExtra3;

  /// No description provided for @copyNotePrivacyExtra4.
  ///
  /// In en, this message translates to:
  /// **'No matching notes'**
  String get copyNotePrivacyExtra4;

  /// No description provided for @copyLocalNote0.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get copyLocalNote0;

  /// No description provided for @copyLocalNote1.
  ///
  /// In en, this message translates to:
  /// **'My notes'**
  String get copyLocalNote1;

  /// No description provided for @copyLocalNote2.
  ///
  /// In en, this message translates to:
  /// **'Add note'**
  String get copyLocalNote2;

  /// No description provided for @copyLocalNote3.
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get copyLocalNote3;

  /// No description provided for @copyLocalNote4.
  ///
  /// In en, this message translates to:
  /// **'Delete note'**
  String get copyLocalNote4;

  /// No description provided for @copyLocalNote5.
  ///
  /// In en, this message translates to:
  /// **'Note text'**
  String get copyLocalNote5;

  /// No description provided for @copyLocalNote6.
  ///
  /// In en, this message translates to:
  /// **'Save note'**
  String get copyLocalNote6;

  /// No description provided for @copyLocalNote7.
  ///
  /// In en, this message translates to:
  /// **'Search notes'**
  String get copyLocalNote7;

  /// No description provided for @copyLocalNote8.
  ///
  /// In en, this message translates to:
  /// **'All books'**
  String get copyLocalNote8;

  /// No description provided for @copyLocalNote9.
  ///
  /// In en, this message translates to:
  /// **'All note types'**
  String get copyLocalNote9;

  /// No description provided for @copyLocalNote10.
  ///
  /// In en, this message translates to:
  /// **'PDF notes'**
  String get copyLocalNote10;

  /// No description provided for @copyLocalNote11.
  ///
  /// In en, this message translates to:
  /// **'Text notes'**
  String get copyLocalNote11;

  /// No description provided for @copyLocalNote12.
  ///
  /// In en, this message translates to:
  /// **'Chapter notes'**
  String get copyLocalNote12;

  /// No description provided for @copyLocalNote13.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get copyLocalNote13;

  /// No description provided for @copyLocalNote14.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get copyLocalNote14;

  /// No description provided for @copyLocalNote15.
  ///
  /// In en, this message translates to:
  /// **'No notes yet'**
  String get copyLocalNote15;

  /// No description provided for @copyLocalNote16.
  ///
  /// In en, this message translates to:
  /// **'Notes stay on this device.'**
  String get copyLocalNote16;

  /// No description provided for @copyLocalNote17.
  ///
  /// In en, this message translates to:
  /// **'Note could not be saved.'**
  String get copyLocalNote17;

  /// No description provided for @copyLocalNote18.
  ///
  /// In en, this message translates to:
  /// **'Original citation'**
  String get copyLocalNote18;

  /// No description provided for @copyLocalNote19.
  ///
  /// In en, this message translates to:
  /// **'Location unavailable'**
  String get copyLocalNote19;

  /// No description provided for @copyLocalNote20.
  ///
  /// In en, this message translates to:
  /// **'Reattach note'**
  String get copyLocalNote20;

  /// No description provided for @copyLocalNote21.
  ///
  /// In en, this message translates to:
  /// **'Open location'**
  String get copyLocalNote21;

  /// No description provided for @copyLocalNote22.
  ///
  /// In en, this message translates to:
  /// **'Delete this note?'**
  String get copyLocalNote22;

  /// No description provided for @copyLocalNote23.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get copyLocalNote23;

  /// No description provided for @copyLocalNote24.
  ///
  /// In en, this message translates to:
  /// **'Choose a page'**
  String get copyLocalNote24;

  /// No description provided for @copyLocalNote25.
  ///
  /// In en, this message translates to:
  /// **'Choose a text block'**
  String get copyLocalNote25;

  /// No description provided for @copyLocalNote26.
  ///
  /// In en, this message translates to:
  /// **'No downloaded text blocks available.'**
  String get copyLocalNote26;

  /// No description provided for @copyLocalNote27.
  ///
  /// In en, this message translates to:
  /// **'Downloads and storage'**
  String get copyLocalNote27;

  /// No description provided for @copyLocalNote28.
  ///
  /// In en, this message translates to:
  /// **'Left to right'**
  String get copyLocalNote28;

  /// No description provided for @copyLocalNote29.
  ///
  /// In en, this message translates to:
  /// **'Right to left'**
  String get copyLocalNote29;

  /// No description provided for @copyLocalNote30.
  ///
  /// In en, this message translates to:
  /// **'Write a note to start your collection.'**
  String get copyLocalNote30;

  /// No description provided for @copyLocalNote31.
  ///
  /// In en, this message translates to:
  /// **'Notes could not be loaded.'**
  String get copyLocalNote31;

  /// No description provided for @copyLocalNote32.
  ///
  /// In en, this message translates to:
  /// **'Chapter note'**
  String get copyLocalNote32;

  /// No description provided for @copyLocalNote33.
  ///
  /// In en, this message translates to:
  /// **'Choose location'**
  String get copyLocalNote33;

  /// No description provided for @copyLocalNote34.
  ///
  /// In en, this message translates to:
  /// **'This book is not available offline.'**
  String get copyLocalNote34;

  /// No description provided for @copyLocalNote35.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get copyLocalNote35;

  /// No description provided for @copyLocalNote36.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get copyLocalNote36;

  /// No description provided for @copyChapterPagesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Chapter pages could not be loaded. Check your connection and retry.'**
  String get copyChapterPagesUnavailable;

  /// No description provided for @copyAddToFavorites9c13814.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get copyAddToFavorites9c13814;

  /// No description provided for @copyAllFormats741be864.
  ///
  /// In en, this message translates to:
  /// **'All formats'**
  String get copyAllFormats741be864;

  /// No description provided for @copyAqeedaheeaa57ce.
  ///
  /// In en, this message translates to:
  /// **'Aqeedah'**
  String get copyAqeedaheeaa57ce;

  /// No description provided for @copyAudio88971439.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get copyAudio88971439;

  /// No description provided for @copyAudioParts2dee55ff.
  ///
  /// In en, this message translates to:
  /// **'Audio parts'**
  String get copyAudioParts2dee55ff;

  /// No description provided for @copyBack5Seconds2ce16940.
  ///
  /// In en, this message translates to:
  /// **'Back 5 seconds'**
  String get copyBack5Seconds2ce16940;

  /// No description provided for @copyBookDetails9c56ec6e.
  ///
  /// In en, this message translates to:
  /// **'Book details'**
  String get copyBookDetails9c56ec6e;

  /// No description provided for @copyBookmarkAPageWhileReadingToFindItHeredf971f0d.
  ///
  /// In en, this message translates to:
  /// **'Bookmark a page while reading to find it here.'**
  String get copyBookmarkAPageWhileReadingToFindItHeredf971f0d;

  /// No description provided for @copyBookmarkAPartWhileBrowsingToFindItHere981f3ad8.
  ///
  /// In en, this message translates to:
  /// **'Bookmark a part while browsing to find it here.'**
  String get copyBookmarkAPartWhileBrowsingToFindItHere981f3ad8;

  /// No description provided for @copyBooksYouReadWillAppearHereb1c15833.
  ///
  /// In en, this message translates to:
  /// **'Books you read will appear here.'**
  String get copyBooksYouReadWillAppearHereb1c15833;

  /// No description provided for @copyBrowseAvailableBooks9b0e3caa.
  ///
  /// In en, this message translates to:
  /// **'Browse available books'**
  String get copyBrowseAvailableBooks9b0e3caa;

  /// No description provided for @copyBrowseTheLibraryToDownloadBooksAndLessonsForOfflineReading700b942e.
  ///
  /// In en, this message translates to:
  /// **'Browse the library to download books and lessons for offline reading'**
  String
  get copyBrowseTheLibraryToDownloadBooksAndLessonsForOfflineReading700b942e;

  /// No description provided for @copyChapter6d901ff2.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get copyChapter6d901ff2;

  /// No description provided for @copyChaptersfae19813.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get copyChaptersfae19813;

  /// No description provided for @copyChooseAudioPart3b815b27.
  ///
  /// In en, this message translates to:
  /// **'Choose audio part'**
  String get copyChooseAudioPart3b815b27;

  /// No description provided for @copyClearFilters240d53c9.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get copyClearFilters240d53c9;

  /// No description provided for @copyClosePlayer92c8c464.
  ///
  /// In en, this message translates to:
  /// **'Close player'**
  String get copyClosePlayer92c8c464;

  /// No description provided for @copyContinueReading7734fcc8.
  ///
  /// In en, this message translates to:
  /// **'Continue reading'**
  String get copyContinueReading7734fcc8;

  /// No description provided for @copyCouldNotLoadFavoritescb3b0dc0.
  ///
  /// In en, this message translates to:
  /// **'Could not load favorites'**
  String get copyCouldNotLoadFavoritescb3b0dc0;

  /// No description provided for @copyCouldNotOpenThisPdfCheckTheFileOrConnection6a7208bf.
  ///
  /// In en, this message translates to:
  /// **'Could not open this PDF. Check the file or connection.'**
  String get copyCouldNotOpenThisPdfCheckTheFileOrConnection6a7208bf;

  /// No description provided for @copyCouldNotPlayThisAudioPartc7b5c7ba.
  ///
  /// In en, this message translates to:
  /// **'Could not play this audio part.'**
  String get copyCouldNotPlayThisAudioPartc7b5c7ba;

  /// No description provided for @copyCouldNotRemoveThisItem45f04b58.
  ///
  /// In en, this message translates to:
  /// **'Could not remove this item.'**
  String get copyCouldNotRemoveThisItem45f04b58;

  /// No description provided for @copyCouldNotUpdateFavorites21b0fbd5.
  ///
  /// In en, this message translates to:
  /// **'Could not update favorites.'**
  String get copyCouldNotUpdateFavorites21b0fbd5;

  /// No description provided for @copyDark45570065.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get copyDark45570065;

  /// No description provided for @copyDismiss265915f3.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get copyDismiss265915f3;

  /// No description provided for @copyDownloadPdf643bf50b.
  ///
  /// In en, this message translates to:
  /// **'Download PDF'**
  String get copyDownloadPdf643bf50b;

  /// No description provided for @copyDownloadAll1b02b3e.
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get copyDownloadAll1b02b3e;

  /// No description provided for @copyDownloadBook77124a46.
  ///
  /// In en, this message translates to:
  /// **'Download book'**
  String get copyDownloadBook77124a46;

  /// No description provided for @copyDownloadBooksForOfflineReading2b30c8a3.
  ///
  /// In en, this message translates to:
  /// **'Download books for offline reading'**
  String get copyDownloadBooksForOfflineReading2b30c8a3;

  /// No description provided for @copyDownloads539307de.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get copyDownloads539307de;

  /// No description provided for @copyDownloadsInProgress83600a0.
  ///
  /// In en, this message translates to:
  /// **'Downloads in progress'**
  String get copyDownloadsInProgress83600a0;

  /// No description provided for @copyExploreTheCollection574807d1.
  ///
  /// In en, this message translates to:
  /// **'Explore the collection'**
  String get copyExploreTheCollection574807d1;

  /// No description provided for @copyExploreTheLibrary5c268010.
  ///
  /// In en, this message translates to:
  /// **'Explore the library'**
  String get copyExploreTheLibrary5c268010;

  /// No description provided for @copyFavorites7c2c53ba.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get copyFavorites7c2c53ba;

  /// No description provided for @copyFiqh33d55ea1.
  ///
  /// In en, this message translates to:
  /// **'Fiqh'**
  String get copyFiqh33d55ea1;

  /// No description provided for @copyForward10Seconds3d8ca28a.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get copyForward10Seconds3d8ca28a;

  /// No description provided for @copyFreeReadingWithoutAnAccountca22f4d1.
  ///
  /// In en, this message translates to:
  /// **'Free reading without an account'**
  String get copyFreeReadingWithoutAnAccountca22f4d1;

  /// No description provided for @copyGo41d0c56b.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get copyGo41d0c56b;

  /// No description provided for @copyGoToLibraryc854220b.
  ///
  /// In en, this message translates to:
  /// **'Go to Library'**
  String get copyGoToLibraryc854220b;

  /// No description provided for @copyGoToPageca467adb.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get copyGoToPageca467adb;

  /// No description provided for @copyHadithb0544d05.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get copyHadithb0544d05;

  /// No description provided for @copyHome52f50eae.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get copyHome52f50eae;

  /// No description provided for @copyImage590ca79a.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get copyImage590ca79a;

  /// No description provided for @copyLanguage9a73db9b.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get copyLanguage9a73db9b;

  /// No description provided for @copyLibrarya8532270.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get copyLibrarya8532270;

  /// No description provided for @copyLight8ad2f8cf.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get copyLight8ad2f8cf;

  /// No description provided for @copyListenToAvailableAudioParts332f8a54.
  ///
  /// In en, this message translates to:
  /// **'Listen to available audio parts'**
  String get copyListenToAvailableAudioParts332f8a54;

  /// No description provided for @copyLoadMore2b7b053e.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get copyLoadMore2b7b053e;

  /// No description provided for @copyLoadingBookInfoa69d1e3a.
  ///
  /// In en, this message translates to:
  /// **'Loading book info...'**
  String get copyLoadingBookInfoa69d1e3a;

  /// No description provided for @copyMinimizef0ffec5d.
  ///
  /// In en, this message translates to:
  /// **'Minimize'**
  String get copyMinimizef0ffec5d;

  /// No description provided for @copyNextdce2da08.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get copyNextdce2da08;

  /// No description provided for @copyNextPart74596b8d.
  ///
  /// In en, this message translates to:
  /// **'Next part'**
  String get copyNextPart74596b8d;

  /// No description provided for @copyNoDownloadsYet6b4c9fd.
  ///
  /// In en, this message translates to:
  /// **'No Downloads Yet'**
  String get copyNoDownloadsYet6b4c9fd;

  /// No description provided for @copyNoAudioPartsAvailable477e25b5.
  ///
  /// In en, this message translates to:
  /// **'No audio parts available'**
  String get copyNoAudioPartsAvailable477e25b5;

  /// No description provided for @copyNoBooksFoundb0d27554.
  ///
  /// In en, this message translates to:
  /// **'No books found'**
  String get copyNoBooksFoundb0d27554;

  /// No description provided for @copyNoFavoriteBooksYet93ea1cd2.
  ///
  /// In en, this message translates to:
  /// **'No favorite books yet'**
  String get copyNoFavoriteBooksYet93ea1cd2;

  /// No description provided for @copyNoFavoritePagesYetfc0cc27c.
  ///
  /// In en, this message translates to:
  /// **'No favorite pages yet'**
  String get copyNoFavoritePagesYetfc0cc27c;

  /// No description provided for @copyNoFavoritePartsYetec5e8ece.
  ///
  /// In en, this message translates to:
  /// **'No favorite parts yet'**
  String get copyNoFavoritePartsYetec5e8ece;

  /// No description provided for @copyNoRecentBooks4c40705b.
  ///
  /// In en, this message translates to:
  /// **'No recent books'**
  String get copyNoRecentBooks4c40705b;

  /// No description provided for @copyNowPlaying988afe05.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get copyNowPlaying988afe05;

  /// No description provided for @copyOfflinec47c37c8.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get copyOfflinec47c37c8;

  /// No description provided for @copyPagee83d9196.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get copyPagee83d9196;

  /// No description provided for @copyParte3596034.
  ///
  /// In en, this message translates to:
  /// **'Part'**
  String get copyParte3596034;

  /// No description provided for @copyParts2cb28fc5.
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get copyParts2cb28fc5;

  /// No description provided for @copyPause44f9bf2d.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get copyPause44f9bf2d;

  /// No description provided for @copyPlay29ab6f83.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get copyPlay29ab6f83;

  /// No description provided for @copyPlayAudioa9e9b30d.
  ///
  /// In en, this message translates to:
  /// **'Play audio'**
  String get copyPlayAudioa9e9b30d;

  /// No description provided for @copyPlaybackSpeed3d7af8ef.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get copyPlaybackSpeed3d7af8ef;

  /// No description provided for @copyPleaseTryAgain743c7de0.
  ///
  /// In en, this message translates to:
  /// **'Please try again.'**
  String get copyPleaseTryAgain743c7de0;

  /// No description provided for @copyPreviousead1fb48.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get copyPreviousead1fb48;

  /// No description provided for @copyPreviousPartb87acd4d.
  ///
  /// In en, this message translates to:
  /// **'Previous part'**
  String get copyPreviousPartb87acd4d;

  /// No description provided for @copyQueue9a9b2a58.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get copyQueue9a9b2a58;

  /// No description provided for @copyQueueIsEmpty6e1d9231.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get copyQueueIsEmpty6e1d9231;

  /// No description provided for @copyReadPdf6a411fa7.
  ///
  /// In en, this message translates to:
  /// **'Read PDF'**
  String get copyReadPdf6a411fa7;

  /// No description provided for @copyReadAndListenToIslamicBooksWhereverYouAree0208735.
  ///
  /// In en, this message translates to:
  /// **'Read and listen to Islamic books, wherever you are.'**
  String get copyReadAndListenToIslamicBooksWhereverYouAree0208735;

  /// No description provided for @copyReadBook617996fa.
  ///
  /// In en, this message translates to:
  /// **'Read book'**
  String get copyReadBook617996fa;

  /// No description provided for @copyReadDescriptiondaba3cd3.
  ///
  /// In en, this message translates to:
  /// **'Read description'**
  String get copyReadDescriptiondaba3cd3;

  /// No description provided for @copyRemove21a5901d.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get copyRemove21a5901d;

  /// No description provided for @copyRemoveFromFavoritesc23fbb86.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get copyRemoveFromFavoritesc23fbb86;

  /// No description provided for @copyRemoveFromHistory834387b4.
  ///
  /// In en, this message translates to:
  /// **'Remove from history?'**
  String get copyRemoveFromHistory834387b4;

  /// No description provided for @copyRemovedFromFavoriteseea0e270.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites'**
  String get copyRemovedFromFavoriteseea0e270;

  /// No description provided for @copyRepeat6626d4a.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get copyRepeat6626d4a;

  /// No description provided for @copyRepeatAlld9f014ad.
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get copyRepeatAlld9f014ad;

  /// No description provided for @copyRepeatOnedc891596.
  ///
  /// In en, this message translates to:
  /// **'Repeat one'**
  String get copyRepeatOnedc891596;

  /// No description provided for @copyResume454d1d8a.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get copyResume454d1d8a;

  /// No description provided for @copyResumeAudiobd4f5428.
  ///
  /// In en, this message translates to:
  /// **'Resume audio'**
  String get copyResumeAudiobd4f5428;

  /// No description provided for @copyResumeFrom4413d35a.
  ///
  /// In en, this message translates to:
  /// **'Resume from'**
  String get copyResumeFrom4413d35a;

  /// No description provided for @copyRetry8036af59.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get copyRetry8036af59;

  /// No description provided for @copySampledcf88fc7.
  ///
  /// In en, this message translates to:
  /// **'Sample'**
  String get copySampledcf88fc7;

  /// No description provided for @copySaveBooksFromTheirDetailsPageToFindThemHerec613eb73.
  ///
  /// In en, this message translates to:
  /// **'Save books from their details page to find them here.'**
  String get copySaveBooksFromTheirDetailsPageToFindThemHerec613eb73;

  /// No description provided for @copySearchBooksAndChapterscddd5d90.
  ///
  /// In en, this message translates to:
  /// **'Search books and chapters'**
  String get copySearchBooksAndChapterscddd5d90;

  /// No description provided for @copySearchTheCollection9f93c5a.
  ///
  /// In en, this message translates to:
  /// **'Search the collection'**
  String get copySearchTheCollection9f93c5a;

  /// No description provided for @copySeeAlla475d9f3.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get copySeeAlla475d9f3;

  /// No description provided for @copySeerah6ee072c7.
  ///
  /// In en, this message translates to:
  /// **'Seerah'**
  String get copySeerah6ee072c7;

  /// No description provided for @copySettings4b058728.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get copySettings4b058728;

  /// No description provided for @copyShowLess4043bfcd.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get copyShowLess4043bfcd;

  /// No description provided for @copyShuffle92e2b8ee.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get copyShuffle92e2b8ee;

  /// No description provided for @copySkipc197c7e2.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get copySkipc197c7e2;

  /// No description provided for @copyStartOver24299867.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get copyStartOver24299867;

  /// No description provided for @copyStreaming8b8881bb.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get copyStreaming8b8881bb;

  /// No description provided for @copySystem8f3184bc.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get copySystem8f3184bc;

  /// No description provided for @copyTafsir362db636.
  ///
  /// In en, this message translates to:
  /// **'Tafsir'**
  String get copyTafsir362db636;

  /// No description provided for @copyText3e142d5e.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get copyText3e142d5e;

  /// No description provided for @copyTheme4eaf7c92.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get copyTheme4eaf7c92;

  /// No description provided for @copyTryADifferentTitleOrChangeYourFilters2198340f.
  ///
  /// In en, this message translates to:
  /// **'Try a different title or change your filters.'**
  String get copyTryADifferentTitleOrChangeYourFilters2198340f;

  /// No description provided for @copyUndo71fd4acf.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get copyUndo71fd4acf;

  /// No description provided for @copyUpNext4b0f2111.
  ///
  /// In en, this message translates to:
  /// **'Up Next'**
  String get copyUpNext4b0f2111;

  /// No description provided for @copyYourReadingLibrarya3d0d0c1.
  ///
  /// In en, this message translates to:
  /// **'Your reading library'**
  String get copyYourReadingLibrarya3d0d0c1;

  /// No description provided for @copyYourSavedReadingPositionWillBeKept49b55fcf.
  ///
  /// In en, this message translates to:
  /// **'Your saved reading position will be kept.'**
  String get copyYourSavedReadingPositionWillBeKept49b55fcf;

  /// No description provided for @legacySettingsAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get legacySettingsAppBarTitle;

  /// No description provided for @legacySettingsSectionAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get legacySettingsSectionAppearance;

  /// No description provided for @legacySettingsSectionReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get legacySettingsSectionReading;

  /// No description provided for @legacySettingsSectionAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get legacySettingsSectionAudio;

  /// No description provided for @legacySettingsSectionLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get legacySettingsSectionLibrary;

  /// No description provided for @legacySettingsSectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get legacySettingsSectionNotifications;

  /// No description provided for @legacySettingsSectionDataManagement.
  ///
  /// In en, this message translates to:
  /// **'Data management'**
  String get legacySettingsSectionDataManagement;

  /// No description provided for @legacySettingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get legacySettingsSectionAbout;

  /// No description provided for @legacyFeedbackSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get legacyFeedbackSectionTitle;

  /// No description provided for @legacySettingsFontSizeForPagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading text size'**
  String get legacySettingsFontSizeForPagesTitle;

  /// No description provided for @legacySettingsAutoScrollTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll'**
  String get legacySettingsAutoScrollTitle;

  /// No description provided for @legacySettingsAutoScrollSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scroll pages automatically'**
  String get legacySettingsAutoScrollSubtitle;

  /// No description provided for @legacySettingsPageScrollDirectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Page direction'**
  String get legacySettingsPageScrollDirectionTitle;

  /// No description provided for @legacySettingsPageScrollVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get legacySettingsPageScrollVertical;

  /// No description provided for @legacySettingsPageScrollHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Horizontal'**
  String get legacySettingsPageScrollHorizontal;

  /// No description provided for @legacySettingsAudioPlayerSpeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get legacySettingsAudioPlayerSpeedTitle;

  /// No description provided for @legacySettingsAutoPlayNextTitle.
  ///
  /// In en, this message translates to:
  /// **'Play next automatically'**
  String get legacySettingsAutoPlayNextTitle;

  /// No description provided for @legacySettingsAutoPlayNextSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Play the next chapter when this chapter ends'**
  String get legacySettingsAutoPlayNextSubtitle;

  /// No description provided for @legacySettingsOfflineModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Offline mode'**
  String get legacySettingsOfflineModeTitle;

  /// No description provided for @legacySettingsOfflineModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show downloaded content only'**
  String get legacySettingsOfflineModeSubtitle;

  /// No description provided for @legacySettingsAutoDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic downloads'**
  String get legacySettingsAutoDownloadTitle;

  /// No description provided for @legacySettingsAutoDownloadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download new chapters automatically'**
  String get legacySettingsAutoDownloadSubtitle;

  /// No description provided for @legacySettingsStorageTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get legacySettingsStorageTitle;

  /// No description provided for @legacySettingsStorageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage downloaded content'**
  String get legacySettingsStorageSubtitle;

  /// No description provided for @legacySettingsNotifyNewBooksTitle.
  ///
  /// In en, this message translates to:
  /// **'New books'**
  String get legacySettingsNotifyNewBooksTitle;

  /// No description provided for @legacySettingsNotifyNewBooksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify me about new books'**
  String get legacySettingsNotifyNewBooksSubtitle;

  /// No description provided for @legacySettingsNotifyUpdatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get legacySettingsNotifyUpdatesTitle;

  /// No description provided for @legacySettingsNotifyUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify me about updates'**
  String get legacySettingsNotifyUpdatesSubtitle;

  /// No description provided for @legacySettingsResetReadingProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset reading progress'**
  String get legacySettingsResetReadingProgressTitle;

  /// No description provided for @legacySettingsResetReadingProgressSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Clear progress for all books and chapters'**
  String get legacySettingsResetReadingProgressSubtitle;

  /// No description provided for @legacySettingsAboutAppTitle.
  ///
  /// In en, this message translates to:
  /// **'About this app'**
  String get legacySettingsAboutAppTitle;

  /// No description provided for @legacySettingsAppVersion.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0.0'**
  String get legacySettingsAppVersion;

  /// No description provided for @legacyFeedbackButtonTitle.
  ///
  /// In en, this message translates to:
  /// **'Send feedback'**
  String get legacyFeedbackButtonTitle;

  /// No description provided for @legacyFeedbackButtonSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Include device and app version information'**
  String get legacyFeedbackButtonSubtitle;

  /// No description provided for @legacySettingsFontSizeDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get legacySettingsFontSizeDialogTitle;

  /// No description provided for @legacySettingsPlayerSpeedDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get legacySettingsPlayerSpeedDialogTitle;

  /// No description provided for @legacyDialogOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get legacyDialogOk;

  /// No description provided for @legacyHomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Islamic Books'**
  String get legacyHomeTitle;

  /// No description provided for @legacyHomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Explore the reading collection'**
  String get legacyHomeSubtitle;

  /// No description provided for @legacyBookDetailsFavoriteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get legacyBookDetailsFavoriteTooltip;

  /// No description provided for @legacyBookDetailsChaptersTitle.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get legacyBookDetailsChaptersTitle;

  /// No description provided for @legacyBookDetailsEmptyChapters.
  ///
  /// In en, this message translates to:
  /// **'No chapters available'**
  String get legacyBookDetailsEmptyChapters;

  /// No description provided for @legacyBookDetailsProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get legacyBookDetailsProgressLabel;

  /// No description provided for @legacyBookDetailsUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get legacyBookDetailsUpdateAvailable;

  /// No description provided for @legacyBookDetailsUpdateBody.
  ///
  /// In en, this message translates to:
  /// **'Download the latest changes.'**
  String get legacyBookDetailsUpdateBody;

  /// No description provided for @legacyBookDetailsUpdateButton.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get legacyBookDetailsUpdateButton;

  /// No description provided for @legacyDownloadsAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get legacyDownloadsAppBarTitle;

  /// No description provided for @legacyDownloadsQueueHeader.
  ///
  /// In en, this message translates to:
  /// **'Download queue'**
  String get legacyDownloadsQueueHeader;

  /// No description provided for @legacyDownloadsRetryTooltip.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get legacyDownloadsRetryTooltip;

  /// No description provided for @legacyDownloadsCancelTooltip.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get legacyDownloadsCancelTooltip;

  /// No description provided for @legacyDownloadsRemoveTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get legacyDownloadsRemoveTooltip;

  /// No description provided for @legacyDownloadsSyncing.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get legacyDownloadsSyncing;

  /// No description provided for @legacyFavoritesAppBarTitle.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get legacyFavoritesAppBarTitle;

  /// No description provided for @legacyFavoritesBooksTab.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get legacyFavoritesBooksTab;

  /// No description provided for @legacyFavoritesChaptersTab.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get legacyFavoritesChaptersTab;

  /// No description provided for @legacyFavoritesPagesTab.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get legacyFavoritesPagesTab;

  /// No description provided for @legacySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search books or chapters…'**
  String get legacySearchHint;

  /// No description provided for @legacySearchEmptyQuery.
  ///
  /// In en, this message translates to:
  /// **'Enter a book or chapter title to search.'**
  String get legacySearchEmptyQuery;

  /// No description provided for @legacySearchBooksSection.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get legacySearchBooksSection;

  /// No description provided for @legacySearchChaptersSection.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get legacySearchChaptersSection;

  /// No description provided for @copyUncategorized.
  ///
  /// In en, this message translates to:
  /// **'Uncategorized'**
  String get copyUncategorized;

  String get copyBookUnfinishedBadge;

  String get copyBookFinishedStatus;

  String get copyBookUnfinishedStatus;
}

class _CopyLocalizationsDelegate
    extends LocalizationsDelegate<CopyLocalizations> {
  const _CopyLocalizationsDelegate();

  @override
  Future<CopyLocalizations> load(Locale locale) {
    return SynchronousFuture<CopyLocalizations>(
      lookupCopyLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['am', 'ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_CopyLocalizationsDelegate old) => false;
}

CopyLocalizations lookupCopyLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'am':
      return CopyLocalizationsAm();
    case 'ar':
      return CopyLocalizationsAr();
    case 'en':
      return CopyLocalizationsEn();
  }

  throw FlutterError(
    'CopyLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
