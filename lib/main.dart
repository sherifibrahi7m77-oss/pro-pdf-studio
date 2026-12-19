import 'dart:convert';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' hide PdfPage;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أوضاع الثيم المدعومة في التطبيق
enum AppThemeMode {
  darkGlowing, // الوضع الليلي الكحلي والبنفسجي المتوهج
  lightSoft, // الوضع النهاري الناعم
  amoledBlack, // وضع AMOLED الأسود الخالص
}

/// فلاتر العرض البصرية داخل قارئ الـ PDF
enum PdfColorFilter {
  normal, // عادي
  darkInverted, // ليلي عاكس للألوان
  sepiaEyeCare, // حماية العين (دافئ)
  highContrast, // تباين عالي للقراءة المركزة
}

/// اتجاه التمرير في قارئ الـ PDF
enum PdfScrollDirection {
  vertical, // تمرير رأسي مستمر
  horizontal, // تقليب أفقي كالكتاب
}

/// نموذج المجلد أو التصنيف لتنظيم الكتب
class BookFolder {
  final String id;
  String name;
  String iconName;
  int colorValue;
  final DateTime createdAt;

  BookFolder({
    required this.id,
    required this.name,
    this.iconName = 'folder',
    this.colorValue = 0xFF7C4DFF,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'iconName': iconName,
    'colorValue': colorValue,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BookFolder.fromJson(Map<String, dynamic> json) => BookFolder(
    id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
    name: json['name'] ?? 'مجلد عام',
    iconName: json['iconName'] ?? 'folder',
    colorValue: json['colorValue'] ?? 0xFF7C4DFF,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'])
        : DateTime.now(),
  );

  BookFolder copyWith({String? name, String? iconName, int? colorValue}) {
    return BookFolder(
      id: id,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      colorValue: colorValue ?? this.colorValue,
      createdAt: createdAt,
    );
  }
}

/// نموذج الكتاب أو المستند في المكتبة
class PdfBook {
  final String id;
  String title;
  String filePath;
  String? folderId;
  int totalPages;
  int currentPage;
  bool isFavorite;
  int totalMinutesRead;
  final DateTime addedAt;
  DateTime lastOpenedAt;
  List<String> tags;
  String author;

  PdfBook({
    required this.id,
    required this.title,
    required this.filePath,
    this.folderId,
    this.totalPages = 1,
    this.currentPage = 1,
    this.isFavorite = false,
    this.totalMinutesRead = 0,
    DateTime? addedAt,
    DateTime? lastOpenedAt,
    List<String>? tags,
    this.author = 'غير محدد',
  }) : addedAt = addedAt ?? DateTime.now(),
       lastOpenedAt = lastOpenedAt ?? DateTime.now(),
       tags = tags ?? [];

  double get progress {
    if (totalPages <= 0) return 0.0;
    return (currentPage / totalPages).clamp(0.0, 1.0);
  }

  int get progressPercentage => (progress * 100).round();

  bool get isCompleted => totalPages > 0 && currentPage >= totalPages;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'filePath': filePath,
    'folderId': folderId,
    'totalPages': totalPages,
    'currentPage': currentPage,
    'isFavorite': isFavorite,
    'totalMinutesRead': totalMinutesRead,
    'addedAt': addedAt.toIso8601String(),
    'lastOpenedAt': lastOpenedAt.toIso8601String(),
    'tags': tags,
    'author': author,
  };

  factory PdfBook.fromJson(Map<String, dynamic> json) => PdfBook(
    id: json['id'] ?? '',
    title: json['title'] ?? 'مستند بدون عنوان',
    filePath: json['filePath'] ?? '',
    folderId: json['folderId'],
    totalPages: json['totalPages'] ?? 1,
    currentPage: json['currentPage'] ?? 1,
    isFavorite: json['isFavorite'] ?? false,
    totalMinutesRead: json['totalMinutesRead'] ?? 0,
    addedAt: json['addedAt'] != null
        ? DateTime.parse(json['addedAt'])
        : DateTime.now(),
    lastOpenedAt: json['lastOpenedAt'] != null
        ? DateTime.parse(json['lastOpenedAt'])
        : DateTime.now(),
    tags: json['tags'] != null ? List<String>.from(json['tags']) : [],
    author: json['author'] ?? 'غير محدد',
  );

  PdfBook copyWith({
    String? title,
    String? filePath,
    String? folderId,
    bool clearFolder = false,
    int? totalPages,
    int? currentPage,
    bool? isFavorite,
    int? totalMinutesRead,
    DateTime? lastOpenedAt,
    List<String>? tags,
    String? author,
  }) {
    return PdfBook(
      id: id,
      title: title ?? this.title,
      filePath: filePath ?? this.filePath,
      folderId: clearFolder ? null : (folderId ?? this.folderId),
      totalPages: totalPages ?? this.totalPages,
      currentPage: currentPage ?? this.currentPage,
      isFavorite: isFavorite ?? this.isFavorite,
      totalMinutesRead: totalMinutesRead ?? this.totalMinutesRead,
      addedAt: addedAt,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      tags: tags ?? List<String>.from(this.tags),
      author: author ?? this.author,
    );
  }
}

/// نموذج الملاحظات المعرفية والبطاقات التعليمية (Flashcards)
class StudyNote {
  final String id;
  final String bookId;
  String bookTitle;
  int pageNumber;
  String title;
  String content;
  String? questionPrompt; // سؤال للمراجعة في وضع الاختبار Flashcard
  int highlightColorValue;
  bool isMastered; // هل أتقن المستخدم هذه المعلومة في وضع الاختبار؟
  final DateTime createdAt;
  DateTime updatedAt;
  List<String> tags;

  StudyNote({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.pageNumber,
    required this.title,
    required this.content,
    this.questionPrompt,
    this.highlightColorValue = 0xFFFFD54F,
    this.isMastered = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? tags,
  }) : createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now(),
       tags = tags ?? [];

  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'bookTitle': bookTitle,
    'pageNumber': pageNumber,
    'title': title,
    'content': content,
    'questionPrompt': questionPrompt,
    'highlightColorValue': highlightColorValue,
    'isMastered': isMastered,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'tags': tags,
  };

  factory StudyNote.fromJson(Map<String, dynamic> json) => StudyNote(
    id: json['id'] ?? '',
    bookId: json['bookId'] ?? '',
    bookTitle: json['bookTitle'] ?? '',
    pageNumber: json['pageNumber'] ?? 1,
    title: json['title'] ?? 'ملاحظة',
    content: json['content'] ?? '',
    questionPrompt: json['questionPrompt'],
    highlightColorValue: json['highlightColorValue'] ?? 0xFFFFD54F,
    isMastered: json['isMastered'] ?? false,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'])
        : DateTime.now(),
    updatedAt: json['updatedAt'] != null
        ? DateTime.parse(json['updatedAt'])
        : DateTime.now(),
    tags: json['tags'] != null ? List<String>.from(json['tags']) : [],
  );

  StudyNote copyWith({
    String? bookTitle,
    int? pageNumber,
    String? title,
    String? content,
    String? questionPrompt,
    int? highlightColorValue,
    bool? isMastered,
    DateTime? updatedAt,
    List<String>? tags,
  }) {
    return StudyNote(
      id: id,
      bookId: bookId,
      bookTitle: bookTitle ?? this.bookTitle,
      pageNumber: pageNumber ?? this.pageNumber,
      title: title ?? this.title,
      content: content ?? this.content,
      questionPrompt: questionPrompt ?? this.questionPrompt,
      highlightColorValue: highlightColorValue ?? this.highlightColorValue,
      isMastered: isMastered ?? this.isMastered,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
      tags: tags ?? List<String>.from(this.tags),
    );
  }
}

/// نموذج الاقتباسات المميزة القابلة للمشاركة كبطاقات مصورة
class BookQuote {
  final String id;
  final String bookId;
  String bookTitle;
  String authorName;
  int pageNumber;
  String quoteText;
  String? personalReflection;
  int cardGradientIndex;
  final DateTime createdAt;

  BookQuote({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    this.authorName = '',
    required this.pageNumber,
    required this.quoteText,
    this.personalReflection,
    this.cardGradientIndex = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'bookTitle': bookTitle,
    'authorName': authorName,
    'pageNumber': pageNumber,
    'quoteText': quoteText,
    'personalReflection': personalReflection,
    'cardGradientIndex': cardGradientIndex,
    'createdAt': createdAt.toIso8601String(),
  };

  factory BookQuote.fromJson(Map<String, dynamic> json) => BookQuote(
    id: json['id'] ?? '',
    bookId: json['bookId'] ?? '',
    bookTitle: json['bookTitle'] ?? '',
    authorName: json['authorName'] ?? '',
    pageNumber: json['pageNumber'] ?? 1,
    quoteText: json['quoteText'] ?? '',
    personalReflection: json['personalReflection'],
    cardGradientIndex: json['cardGradientIndex'] ?? 0,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'])
        : DateTime.now(),
  );
}

/// نموذج الإشارات المرجعية (Bookmarks) داخل الكتب
class PageBookmark {
  final String id;
  final String bookId;
  final int pageNumber;
  String label;
  int colorValue;
  final DateTime createdAt;

  PageBookmark({
    required this.id,
    required this.bookId,
    required this.pageNumber,
    required this.label,
    this.colorValue = 0xFF00E5FF,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'pageNumber': pageNumber,
    'label': label,
    'colorValue': colorValue,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PageBookmark.fromJson(Map<String, dynamic> json) => PageBookmark(
    id: json['id'] ?? '',
    bookId: json['bookId'] ?? '',
    pageNumber: json['pageNumber'] ?? 1,
    label: json['label'] ?? 'إشارة مرجعية',
    colorValue: json['colorValue'] ?? 0xFF00E5FF,
    createdAt: json['createdAt'] != null
        ? DateTime.parse(json['createdAt'])
        : DateTime.now(),
  );
}

/// نموذج إحصائيات القراءة اليومية (للمخطط البياني الأسبوعي والهدف اليومي)
class DailyReadingStat {
  final String dateKey; // بصيغة YYYY-MM-DD
  int minutesRead;
  int pagesRead;
  int notesCreated;

  DailyReadingStat({
    required this.dateKey,
    this.minutesRead = 0,
    this.pagesRead = 0,
    this.notesCreated = 0,
  });

  Map<String, dynamic> toJson() => {
    'dateKey': dateKey,
    'minutesRead': minutesRead,
    'pagesRead': pagesRead,
    'notesCreated': notesCreated,
  };

  factory DailyReadingStat.fromJson(Map<String, dynamic> json) =>
      DailyReadingStat(
        dateKey: json['dateKey'] ?? '',
        minutesRead: json['minutesRead'] ?? 0,
        pagesRead: json['pagesRead'] ?? 0,
        notesCreated: json['notesCreated'] ?? 0,
      );
}

/// نموذج سجل جلسات القراءة والتركيز (Pomodoro & Focus Sessions)
class ReadingSessionLog {
  final String id;
  final String bookId;
  final String bookTitle;
  final int durationMinutes;
  final int pagesCovered;
  final DateTime completedAt;
  final bool wasPomodoroCompleted;

  ReadingSessionLog({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.durationMinutes,
    this.pagesCovered = 0,
    DateTime? completedAt,
    this.wasPomodoroCompleted = false,
  }) : completedAt = completedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'bookId': bookId,
    'bookTitle': bookTitle,
    'durationMinutes': durationMinutes,
    'pagesCovered': pagesCovered,
    'completedAt': completedAt.toIso8601String(),
    'wasPomodoroCompleted': wasPomodoroCompleted,
  };

  factory ReadingSessionLog.fromJson(Map<String, dynamic> json) =>
      ReadingSessionLog(
        id: json['id'] ?? '',
        bookId: json['bookId'] ?? '',
        bookTitle: json['bookTitle'] ?? '',
        durationMinutes: json['durationMinutes'] ?? 0,
        pagesCovered: json['pagesCovered'] ?? 0,
        completedAt: json['completedAt'] != null
            ? DateTime.parse(json['completedAt'])
            : DateTime.now(),
        wasPomodoroCompleted: json['wasPomodoroCompleted'] ?? false,
      );
}

/// إعدادات التطبيق وتفضيلات القراءة المحفوظة
class AppSettings {
  AppThemeMode themeMode;
  int dailyGoalMinutes;
  int pomodoroDurationMinutes;
  PdfColorFilter defaultPdfFilter;
  PdfScrollDirection defaultScrollDirection;
  bool keepScreenAwake;
  bool showSmartNotePill;
  double defaultPageMargin;

  AppSettings({
    this.themeMode = AppThemeMode.darkGlowing,
    this.dailyGoalMinutes = 30,
    this.pomodoroDurationMinutes = 25,
    this.defaultPdfFilter = PdfColorFilter.normal,
    this.defaultScrollDirection = PdfScrollDirection.vertical,
    this.keepScreenAwake = true,
    this.showSmartNotePill = true,
    this.defaultPageMargin = 24.0,
  });

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.index,
    'dailyGoalMinutes': dailyGoalMinutes,
    'pomodoroDurationMinutes': pomodoroDurationMinutes,
    'defaultPdfFilter': defaultPdfFilter.index,
    'defaultScrollDirection': defaultScrollDirection.index,
    'keepScreenAwake': keepScreenAwake,
    'showSmartNotePill': showSmartNotePill,
    'defaultPageMargin': defaultPageMargin,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    themeMode:
        AppThemeMode.values[(json['themeMode'] ?? 0).clamp(
          0,
          AppThemeMode.values.length - 1,
        )],
    dailyGoalMinutes: json['dailyGoalMinutes'] ?? 30,
    pomodoroDurationMinutes: json['pomodoroDurationMinutes'] ?? 25,
    defaultPdfFilter:
        PdfColorFilter.values[(json['defaultPdfFilter'] ?? 0).clamp(
          0,
          PdfColorFilter.values.length - 1,
        )],
    defaultScrollDirection:
        PdfScrollDirection.values[(json['defaultScrollDirection'] ?? 0).clamp(
          0,
          PdfScrollDirection.values.length - 1,
        )],
    keepScreenAwake: json['keepScreenAwake'] ?? true,
    showSmartNotePill: json['showSmartNotePill'] ?? true,
    defaultPageMargin: (json['defaultPageMargin'] ?? 24.0).toDouble(),
  );
}

/// المحرك المركزي لإدارة الحالة والتخزين عبر SharedPreferences
class KnowledgeStorageEngine extends ChangeNotifier {
  static const String _keyBooks = 'pro_pdf_books_v1';
  static const String _keyFolders = 'pro_pdf_folders_v1';
  static const String _keyNotes = 'pro_pdf_notes_v1';
  static const String _keyQuotes = 'pro_pdf_quotes_v1';
  static const String _keyBookmarks = 'pro_pdf_bookmarks_v1';
  static const String _keyDailyStats = 'pro_pdf_daily_stats_v1';
  static const String _keySessions = 'pro_pdf_sessions_v1';
  static const String _keySettings = 'pro_pdf_settings_v1';

  SharedPreferences? _prefs;
  bool _isInitialized = false;

  List<PdfBook> _books = [];
  List<BookFolder> _folders = [];
  List<StudyNote> _notes = [];
  List<BookQuote> _quotes = [];
  List<PageBookmark> _bookmarks = [];
  Map<String, DailyReadingStat> _dailyStats = {};
  List<ReadingSessionLog> _sessions = [];
  AppSettings _settings = AppSettings();

  bool get isInitialized => _isInitialized;
  List<PdfBook> get books => List.unmodifiable(_books);
  List<BookFolder> get folders => List.unmodifiable(_folders);
  List<StudyNote> get notes => List.unmodifiable(_notes);
  List<BookQuote> get quotes => List.unmodifiable(_quotes);
  List<PageBookmark> get bookmarks => List.unmodifiable(_bookmarks);
  List<ReadingSessionLog> get sessions => List.unmodifiable(_sessions);
  AppSettings get settings => _settings;

  /// تهيئة المحرك وقراءة جميع البيانات من التخزين المحلي
  Future<void> init() async {
    if (_isInitialized) return;
    _prefs = await SharedPreferences.getInstance();
    await _loadAllData();
    _ensureDefaultFolders();
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> _loadAllData() async {
    if (_prefs == null) return;

    // تحميل الإعدادات
    final settingsRaw = _prefs!.getString(_keySettings);
    if (settingsRaw != null) {
      try {
        _settings = AppSettings.fromJson(jsonDecode(settingsRaw));
      } catch (_) {
        _settings = AppSettings();
      }
    }

    // تحميل المجلدات
    final foldersRaw = _prefs!.getString(_keyFolders);
    if (foldersRaw != null) {
      try {
        final List<dynamic> list = jsonDecode(foldersRaw);
        _folders = list.map((e) => BookFolder.fromJson(e)).toList();
      } catch (_) {
        _folders = [];
      }
    }

    // تحميل الكتب
    final booksRaw = _prefs!.getString(_keyBooks);
    if (booksRaw != null) {
      try {
        final List<dynamic> list = jsonDecode(booksRaw);
        _books = list.map((e) => PdfBook.fromJson(e)).toList();
      } catch (_) {
        _books = [];
      }
    }

    // تحميل الملاحظات
    final notesRaw = _prefs!.getString(_keyNotes);
    if (notesRaw != null) {
      try {
        final List<dynamic> list = jsonDecode(notesRaw);
        _notes = list.map((e) => StudyNote.fromJson(e)).toList();
      } catch (_) {
        _notes = [];
      }
    }

    // تحميل الاقتباسات
    final quotesRaw = _prefs!.getString(_keyQuotes);
    if (quotesRaw != null) {
      try {
        final List<dynamic> list = jsonDecode(quotesRaw);
        _quotes = list.map((e) => BookQuote.fromJson(e)).toList();
      } catch (_) {
        _quotes = [];
      }
    }

    // تحميل الإشارات المرجعية
    final bookmarksRaw = _prefs!.getString(_keyBookmarks);
    if (bookmarksRaw != null) {
      try {
        final List<dynamic> list = jsonDecode(bookmarksRaw);
        _bookmarks = list.map((e) => PageBookmark.fromJson(e)).toList();
      } catch (_) {
        _bookmarks = [];
      }
    }

    // تحميل الإحصائيات اليومية
    final statsRaw = _prefs!.getString(_keyDailyStats);
    if (statsRaw != null) {
      try {
        final Map<String, dynamic> map = jsonDecode(statsRaw);
        _dailyStats = map.map(
          (key, value) => MapEntry(key, DailyReadingStat.fromJson(value)),
        );
      } catch (_) {
        _dailyStats = {};
      }
    }

    // تحميل سجل الجلسات
    final sessionsRaw = _prefs!.getString(_keySessions);
    if (sessionsRaw != null) {
      try {
        final List<dynamic> list = jsonDecode(sessionsRaw);
        _sessions = list.map((e) => ReadingSessionLog.fromJson(e)).toList();
      } catch (_) {
        _sessions = [];
      }
    }
  }

  void _ensureDefaultFolders() {
    if (_folders.isEmpty) {
      _folders = [
        BookFolder(
          id: 'folder_study',
          name: 'الدراسة والأبحاث',
          iconName: 'school',
          colorValue: 0xFF7C4DFF,
        ),
        BookFolder(
          id: 'folder_books',
          name: 'الكتب الثقافية',
          iconName: 'menu_book',
          colorValue: 0xFF00E5FF,
        ),
        BookFolder(
          id: 'folder_work',
          name: 'ملفات العمل',
          iconName: 'work',
          colorValue: 0xFFFFAB40,
        ),
      ];
      _saveFolders();
    }
  }

  // دوال الحفظ الفردية
  Future<void> _saveSettings() async =>
      await _prefs?.setString(_keySettings, jsonEncode(_settings.toJson()));

  Future<void> _saveFolders() async => await _prefs?.setString(
    _keyFolders,
    jsonEncode(_folders.map((e) => e.toJson()).toList()),
  );

  Future<void> _saveBooks() async => await _prefs?.setString(
    _keyBooks,
    jsonEncode(_books.map((e) => e.toJson()).toList()),
  );

  Future<void> _saveNotes() async => await _prefs?.setString(
    _keyNotes,
    jsonEncode(_notes.map((e) => e.toJson()).toList()),
  );

  Future<void> _saveQuotes() async => await _prefs?.setString(
    _keyQuotes,
    jsonEncode(_quotes.map((e) => e.toJson()).toList()),
  );

  Future<void> _saveBookmarks() async => await _prefs?.setString(
    _keyBookmarks,
    jsonEncode(_bookmarks.map((e) => e.toJson()).toList()),
  );

  Future<void> _saveDailyStats() async => await _prefs?.setString(
    _keyDailyStats,
    jsonEncode(_dailyStats.map((k, v) => MapEntry(k, v.toJson()))),
  );

  Future<void> _saveSessions() async => await _prefs?.setString(
    _keySessions,
    jsonEncode(_sessions.map((e) => e.toJson()).toList()),
  );

  // ==================== إدارة الإعدادات ====================

  Future<void> updateThemeMode(AppThemeMode mode) async {
    _settings.themeMode = mode;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> updateDailyGoal(int minutes) async {
    _settings.dailyGoalMinutes = minutes.clamp(5, 600);
    await _saveSettings();
    notifyListeners();
  }

  Future<void> updatePomodoroDuration(int minutes) async {
    _settings.pomodoroDurationMinutes = minutes.clamp(5, 120);
    await _saveSettings();
    notifyListeners();
  }

  Future<void> updateDefaultReaderPreferences({
    PdfColorFilter? filter,
    PdfScrollDirection? scrollDirection,
    bool? keepScreenAwake,
    bool? showSmartNotePill,
  }) async {
    if (filter != null) _settings.defaultPdfFilter = filter;
    if (scrollDirection != null) {
      _settings.defaultScrollDirection = scrollDirection;
    }
    if (keepScreenAwake != null) _settings.keepScreenAwake = keepScreenAwake;
    if (showSmartNotePill != null) {
      _settings.showSmartNotePill = showSmartNotePill;
    }
    await _saveSettings();
    notifyListeners();
  }

  // ==================== إدارة المجلدات ====================

  Future<void> addFolder(
    String name, {
    int colorValue = 0xFF7C4DFF,
    String iconName = 'folder',
  }) async {
    final folder = BookFolder(
      id: 'fld_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      colorValue: colorValue,
      iconName: iconName,
    );
    _folders.add(folder);
    await _saveFolders();
    notifyListeners();
  }

  Future<void> updateFolder(BookFolder updated) async {
    final idx = _folders.indexWhere((f) => f.id == updated.id);
    if (idx != -1) {
      _folders[idx] = updated;
      await _saveFolders();
      notifyListeners();
    }
  }

  Future<void> deleteFolder(String folderId) async {
    _folders.removeWhere((f) => f.id == folderId);
    for (int i = 0; i < _books.length; i++) {
      if (_books[i].folderId == folderId) {
        _books[i] = _books[i].copyWith(clearFolder: true);
      }
    }
    await _saveFolders();
    await _saveBooks();
    notifyListeners();
  }

  // ==================== إدارة الكتب ====================

  Future<PdfBook> addBook({
    required String title,
    required String filePath,
    String? folderId,
    int totalPages = 1,
    String author = 'غير محدد',
  }) async {
    // التحقق من عدم تكرار المسار
    final existingIdx = _books.indexWhere((b) => b.filePath == filePath);
    if (existingIdx != -1) {
      final updated = _books[existingIdx].copyWith(
        lastOpenedAt: DateTime.now(),
      );
      _books[existingIdx] = updated;
      await _saveBooks();
      notifyListeners();
      return updated;
    }

    final book = PdfBook(
      id: 'bk_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      filePath: filePath,
      folderId: folderId,
      totalPages: totalPages,
      author: author,
    );
    _books.insert(0, book);
    await _saveBooks();
    notifyListeners();
    return book;
  }

  Future<void> updateBook(PdfBook updated) async {
    final idx = _books.indexWhere((b) => b.id == updated.id);
    if (idx != -1) {
      _books[idx] = updated;
      await _saveBooks();
      notifyListeners();
    }
  }

  Future<void> updateBookProgress({
    required String bookId,
    required int currentPage,
    required int totalPages,
  }) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx != -1) {
      final oldPage = _books[idx].currentPage;
      final pagesDiff = (currentPage - oldPage).abs();
      _books[idx] = _books[idx].copyWith(
        currentPage: currentPage.clamp(1, totalPages > 0 ? totalPages : 1),
        totalPages: totalPages > 0 ? totalPages : _books[idx].totalPages,
        lastOpenedAt: DateTime.now(),
      );
      if (pagesDiff > 0 && pagesDiff <= 20) {
        _recordDailyPages(pagesDiff);
      }
      await _saveBooks();
      notifyListeners();
    }
  }

  Future<void> toggleBookFavorite(String bookId) async {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx != -1) {
      _books[idx] = _books[idx].copyWith(isFavorite: !_books[idx].isFavorite);
      await _saveBooks();
      notifyListeners();
    }
  }

  Future<void> deleteBook(String bookId, {bool deleteNotesToo = false}) async {
    _books.removeWhere((b) => b.id == bookId);
    _bookmarks.removeWhere((bm) => bm.bookId == bookId);
    if (deleteNotesToo) {
      _notes.removeWhere((n) => n.bookId == bookId);
      await _saveNotes();
    }
    await _saveBooks();
    await _saveBookmarks();
    notifyListeners();
  }

  // ==================== إدارة الملاحظات ====================

  Future<StudyNote> addNote({
    required String bookId,
    required String bookTitle,
    required int pageNumber,
    required String title,
    required String content,
    String? questionPrompt,
    int highlightColorValue = 0xFFFFD54F,
    List<String>? tags,
  }) async {
    final note = StudyNote(
      id: 'nt_${DateTime.now().millisecondsSinceEpoch}',
      bookId: bookId,
      bookTitle: bookTitle,
      pageNumber: pageNumber,
      title: title.trim().isEmpty ? 'ملاحظة صفحة $pageNumber' : title.trim(),
      content: content.trim(),
      questionPrompt: questionPrompt?.trim(),
      highlightColorValue: highlightColorValue,
      tags: tags,
    );
    _notes.insert(0, note);
    _recordDailyNoteCreated();
    await _saveNotes();
    notifyListeners();
    return note;
  }

  Future<void> updateNote(StudyNote updated) async {
    final idx = _notes.indexWhere((n) => n.id == updated.id);
    if (idx != -1) {
      _notes[idx] = updated.copyWith(updatedAt: DateTime.now());
      await _saveNotes();
      notifyListeners();
    }
  }

  Future<void> toggleNoteMastered(String noteId) async {
    final idx = _notes.indexWhere((n) => n.id == noteId);
    if (idx != -1) {
      _notes[idx] = _notes[idx].copyWith(isMastered: !_notes[idx].isMastered);
      await _saveNotes();
      notifyListeners();
    }
  }

  Future<void> deleteNote(String noteId) async {
    _notes.removeWhere((n) => n.id == noteId);
    await _saveNotes();
    notifyListeners();
  }

  List<StudyNote> getNotesForBook(String bookId) {
    final list = _notes.where((n) => n.bookId == bookId).toList();
    list.sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    return list;
  }

  List<StudyNote> getNotesForPage(String bookId, int pageNumber) {
    return _notes
        .where((n) => n.bookId == bookId && n.pageNumber == pageNumber)
        .toList();
  }

  // ==================== إدارة الاقتباسات ====================

  Future<BookQuote> addQuote({
    required String bookId,
    required String bookTitle,
    String authorName = '',
    required int pageNumber,
    required String quoteText,
    String? personalReflection,
    int cardGradientIndex = 0,
  }) async {
    final quote = BookQuote(
      id: 'qt_${DateTime.now().millisecondsSinceEpoch}',
      bookId: bookId,
      bookTitle: bookTitle,
      authorName: authorName,
      pageNumber: pageNumber,
      quoteText: quoteText.trim(),
      personalReflection: personalReflection?.trim(),
      cardGradientIndex: cardGradientIndex,
    );
    _quotes.insert(0, quote);
    await _saveQuotes();
    notifyListeners();
    return quote;
  }

  Future<void> deleteQuote(String quoteId) async {
    _quotes.removeWhere((q) => q.id == quoteId);
    await _saveQuotes();
    notifyListeners();
  }

  // ==================== إدارة الإشارات المرجعية ====================

  Future<void> addOrUpdateBookmark({
    required String bookId,
    required int pageNumber,
    required String label,
    int colorValue = 0xFF00E5FF,
  }) async {
    final existingIdx = _bookmarks.indexWhere(
      (b) => b.bookId == bookId && b.pageNumber == pageNumber,
    );
    if (existingIdx != -1) {
      _bookmarks[existingIdx] = PageBookmark(
        id: _bookmarks[existingIdx].id,
        bookId: bookId,
        pageNumber: pageNumber,
        label: label.trim().isEmpty ? 'صفحة $pageNumber' : label.trim(),
        colorValue: colorValue,
        createdAt: _bookmarks[existingIdx].createdAt,
      );
    } else {
      _bookmarks.add(
        PageBookmark(
          id: 'bm_${DateTime.now().millisecondsSinceEpoch}',
          bookId: bookId,
          pageNumber: pageNumber,
          label: label.trim().isEmpty ? 'صفحة $pageNumber' : label.trim(),
          colorValue: colorValue,
        ),
      );
    }
    await _saveBookmarks();
    notifyListeners();
  }

  Future<void> deleteBookmark(String bookmarkId) async {
    _bookmarks.removeWhere((b) => b.id == bookmarkId);
    await _saveBookmarks();
    notifyListeners();
  }

  List<PageBookmark> getBookmarksForBook(String bookId) {
    final list = _bookmarks.where((b) => b.bookId == bookId).toList();
    list.sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    return list;
  }

  bool isPageBookmarked(String bookId, int pageNumber) {
    return _bookmarks.any(
      (b) => b.bookId == bookId && b.pageNumber == pageNumber,
    );
  }

  // ==================== الإحصائيات وجلسات القراءة ====================

  String _formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DailyReadingStat _getOrCreateTodayStat() {
    final key = _formatDateKey(DateTime.now());
    return _dailyStats.putIfAbsent(key, () => DailyReadingStat(dateKey: key));
  }

  void _recordDailyPages(int pages) {
    final stat = _getOrCreateTodayStat();
    stat.pagesRead += pages;
    _saveDailyStats();
  }

  void _recordDailyNoteCreated() {
    final stat = _getOrCreateTodayStat();
    stat.notesCreated += 1;
    _saveDailyStats();
  }

  Future<void> logReadingMinutes({
    required String bookId,
    required String bookTitle,
    required int minutes,
    int pagesCovered = 0,
    bool wasPomodoroCompleted = false,
  }) async {
    if (minutes <= 0) return;

    // تحديث وقت الكتاب
    final bookIdx = _books.indexWhere((b) => b.id == bookId);
    if (bookIdx != -1) {
      _books[bookIdx] = _books[bookIdx].copyWith(
        totalMinutesRead: _books[bookIdx].totalMinutesRead + minutes,
        lastOpenedAt: DateTime.now(),
      );
      await _saveBooks();
    }

    // تحديث إحصائية اليوم
    final stat = _getOrCreateTodayStat();
    stat.minutesRead += minutes;
    await _saveDailyStats();

    // إضافة سجل الجلسة
    _sessions.insert(
      0,
      ReadingSessionLog(
        id: 'ses_${DateTime.now().millisecondsSinceEpoch}',
        bookId: bookId,
        bookTitle: bookTitle,
        durationMinutes: minutes,
        pagesCovered: pagesCovered,
        wasPomodoroCompleted: wasPomodoroCompleted,
      ),
    );
    if (_sessions.length > 200) {
      _sessions = _sessions.sublist(0, 200);
    }
    await _saveSessions();
    notifyListeners();
  }

  int get todayMinutesRead {
    final key = _formatDateKey(DateTime.now());
    return _dailyStats[key]?.minutesRead ?? 0;
  }

  double get todayGoalProgress {
    if (_settings.dailyGoalMinutes <= 0) return 0.0;
    return (todayMinutesRead / _settings.dailyGoalMinutes).clamp(0.0, 1.0);
  }

  int get totalMinutesAllTime {
    return _dailyStats.values.fold(0, (sum, item) => sum + item.minutesRead);
  }

  /// حساب سلسلة الأيام المتتالية (Reading Streak)
  int get currentStreakDays {
    int streak = 0;
    DateTime checkDate = DateTime.now();

    // إذا لم يقرأ اليوم بعد، نتحقق من الأمس للحفاظ على السلسلة نشطة
    final todayKey = _formatDateKey(checkDate);
    if ((_dailyStats[todayKey]?.minutesRead ?? 0) == 0) {
      checkDate = checkDate.subtract(const Duration(days: 1));
    }

    while (true) {
      final key = _formatDateKey(checkDate);
      final mins = _dailyStats[key]?.minutesRead ?? 0;
      if (mins > 0) {
        streak++;
        checkDate = checkDate.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  /// إرجاع بيانات آخر 7 أيام للمخطط البياني الأسبوعي (من الأقدم للأحدث)
  List<DailyReadingStat> getLast7DaysStats() {
    final List<DailyReadingStat> result = [];
    final now = DateTime.now();
    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final key = _formatDateKey(date);
      result.add(_dailyStats[key] ?? DailyReadingStat(dateKey: key));
    }
    return result;
  }

  // ==================== النسخ الاحتياطي والاستعادة ====================

  /// تصدير جميع بيانات التطبيق بصيغة JSON منظمة
  String exportFullBackupJson() {
    final backupMap = {
      'app': 'Pro PDF & Knowledge Studio',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': _settings.toJson(),
      'folders': _folders.map((e) => e.toJson()).toList(),
      'books': _books.map((e) => e.toJson()).toList(),
      'notes': _notes.map((e) => e.toJson()).toList(),
      'quotes': _quotes.map((e) => e.toJson()).toList(),
      'bookmarks': _bookmarks.map((e) => e.toJson()).toList(),
      'dailyStats': _dailyStats.map((k, v) => MapEntry(k, v.toJson())),
      'sessions': _sessions.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(backupMap);
  }

  /// تصدير ملخص نصي (TXT) لجميع الملاحظات والاقتباسات
  String exportKnowledgeAsReadableText() {
    final buffer = StringBuffer();
    buffer.writeln('==================================================');
    buffer.writeln('   Pro PDF & Knowledge Studio - أرشيف المعرفة');
    buffer.writeln(
      '   تاريخ التصدير: ${DateTime.now().toString().split('.').first}',
    );
    buffer.writeln('==================================================\n');

    buffer.writeln('>>> الملاحظات المعرفية (${_notes.length}) <<<\n');
    for (final note in _notes) {
      buffer.writeln('• الكتاب: ${note.bookTitle} (صفحة ${note.pageNumber})');
      buffer.writeln('  العنوان: ${note.title}');
      buffer.writeln('  المحتوى: ${note.content}');
      if (note.questionPrompt != null && note.questionPrompt!.isNotEmpty) {
        buffer.writeln('  سؤال المراجعة: ${note.questionPrompt}');
      }
      buffer.writeln('--------------------------------------------------');
    }

    buffer.writeln('\n>>> الاقتباسات المحفوظة (${_quotes.length}) <<<\n');
    for (final quote in _quotes) {
      buffer.writeln('«${quote.quoteText}»');
      buffer.writeln('— ${quote.bookTitle} (صفحة ${quote.pageNumber})');
      if (quote.personalReflection != null &&
          quote.personalReflection!.isNotEmpty) {
        buffer.writeln('  تأمل شخصي: ${quote.personalReflection}');
      }
      buffer.writeln('--------------------------------------------------');
    }

    return buffer.toString();
  }

  /// استعادة البيانات من ملف JSON
  Future<bool> importFullBackupJson(String jsonString) async {
    try {
      final Map<String, dynamic> data = jsonDecode(jsonString);
      if (data['app'] != 'Pro PDF & Knowledge Studio') {
        return false;
      }

      if (data['settings'] != null) {
        _settings = AppSettings.fromJson(data['settings']);
      }
      if (data['folders'] != null) {
        _folders = (data['folders'] as List)
            .map((e) => BookFolder.fromJson(e))
            .toList();
      }
      if (data['books'] != null) {
        _books = (data['books'] as List)
            .map((e) => PdfBook.fromJson(e))
            .toList();
      }
      if (data['notes'] != null) {
        _notes = (data['notes'] as List)
            .map((e) => StudyNote.fromJson(e))
            .toList();
      }
      if (data['quotes'] != null) {
        _quotes = (data['quotes'] as List)
            .map((e) => BookQuote.fromJson(e))
            .toList();
      }
      if (data['bookmarks'] != null) {
        _bookmarks = (data['bookmarks'] as List)
            .map((e) => PageBookmark.fromJson(e))
            .toList();
      }
      if (data['dailyStats'] != null) {
        final Map<String, dynamic> statsMap = data['dailyStats'];
        _dailyStats = statsMap.map(
          (k, v) => MapEntry(k, DailyReadingStat.fromJson(v)),
        );
      }
      if (data['sessions'] != null) {
        _sessions = (data['sessions'] as List)
            .map((e) => ReadingSessionLog.fromJson(e))
            .toList();
      }

      await Future.wait([
        _saveSettings(),
        _saveFolders(),
        _saveBooks(),
        _saveNotes(),
        _saveQuotes(),
        _saveBookmarks(),
        _saveDailyStats(),
        _saveSessions(),
      ]);

      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// لوحة الألوان الديناميكية المخصصة لكل ثيم
class StudioPalette {
  final AppThemeMode mode;
  final Color backgroundPrimary;
  final Color backgroundSecondary;
  final Color surfaceCard;
  final Color glassFill;
  final Color glassBorder;
  final Color accentPrimary;
  final Color accentSecondary;
  final Color accentGlow;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final bool isDark;

  const StudioPalette({
    required this.mode,
    required this.backgroundPrimary,
    required this.backgroundSecondary,
    required this.surfaceCard,
    required this.glassFill,
    required this.glassBorder,
    required this.accentPrimary,
    required this.accentSecondary,
    required this.accentGlow,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.isDark,
  });

  /// 1. الوضع الليلي الكحلي والبنفسجي المتوهج (#070B1E و #240B36)
  static const StudioPalette darkGlowing = StudioPalette(
    mode: AppThemeMode.darkGlowing,
    backgroundPrimary: Color(0xFF070B1E),
    backgroundSecondary: Color(0xFF240B36),
    surfaceCard: Color(0xFF111633),
    glassFill: Color(0x1EFFFFFF),
    glassBorder: Color(0x33FFFFFF),
    accentPrimary: Color(0xFF8B5CF6),
    accentSecondary: Color(0xFF00E5FF),
    accentGlow: Color(0xFF6D28D9),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFCBD5E1),
    textMuted: Color(0xFF94A3B8),
    success: Color(0xFF10B981),
    warning: Color(0xFFF59E0B),
    danger: Color(0xFFEF4444),
    isDark: true,
  );

  /// 2. الوضع النهاري الناعم (Light Soft)
  static const StudioPalette lightSoft = StudioPalette(
    mode: AppThemeMode.lightSoft,
    backgroundPrimary: Color(0xFFF3F6FC),
    backgroundSecondary: Color(0xFFE6ECF8),
    surfaceCard: Color(0xFFFFFFFF),
    glassFill: Color(0xB8FFFFFF),
    glassBorder: Color(0x336366F1),
    accentPrimary: Color(0xFF5B21B6),
    accentSecondary: Color(0xFF0284C7),
    accentGlow: Color(0xFF8B5CF6),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF334155),
    textMuted: Color(0xFF64748B),
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    isDark: false,
  );

  /// 3. وضع AMOLED الأسود الخالص لتوفير الطاقة والقراءة الليلية العميقة
  static const StudioPalette amoledBlack = StudioPalette(
    mode: AppThemeMode.amoledBlack,
    backgroundPrimary: Color(0xFF000000),
    backgroundSecondary: Color(0xFF09090F),
    surfaceCard: Color(0xFF0D0D14),
    glassFill: Color(0x16FFFFFF),
    glassBorder: Color(0x28FFFFFF),
    accentPrimary: Color(0xFFA855F7),
    accentSecondary: Color(0xFF22D3EE),
    accentGlow: Color(0xFF7E22CE),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFD4D4D8),
    textMuted: Color(0xFF71717A),
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    isDark: true,
  );

  static StudioPalette fromMode(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.darkGlowing:
        return darkGlowing;
      case AppThemeMode.lightSoft:
        return lightSoft;
      case AppThemeMode.amoledBlack:
        return amoledBlack;
    }
  }

  /// بناء ThemeData كامل مع خط GoogleFonts.cairo ودعم RTL
  ThemeData toThemeData() {
    final baseTextTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    final cairoTextTheme = GoogleFonts.cairoTextTheme(baseTextTheme)
        .apply(bodyColor: textPrimary, displayColor: textPrimary);

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: backgroundPrimary,
      primaryColor: accentPrimary,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: accentPrimary,
        onPrimary: Colors.white,
        secondary: accentSecondary,
        onSecondary: isDark ? Colors.black : Colors.white,
        error: danger,
        onError: Colors.white,
        surface: surfaceCard,
        onSurface: textPrimary,
      ),
      textTheme: cairoTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        iconTheme: IconThemeData(color: textPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04),
        hintStyle: GoogleFonts.cairo(color: textMuted, fontSize: 14),
        labelStyle: GoogleFonts.cairo(color: textSecondary, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: accentPrimary, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentPrimary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.cairo(
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: glassBorder),
        ),
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
      ),
    );
  }
}

/// أدوات مساعدة للنسخ واللصق والإشعارات السريعة الموحدة
class StudioClipboardHelper {
  static Future<void> copyText(
    BuildContext context,
    String text, {
    String successMessage = 'تم نسخ النص إلى الحافظة بنجاح',
  }) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showStudioSnackBar(context, successMessage, isSuccess: true);
  }

  static Future<void> pasteIntoController(
    BuildContext context,
    TextEditingController controller, {
    bool append = false,
  }) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final pasted = data?.text ?? '';
    if (pasted.isEmpty) {
      if (!context.mounted) return;
      showStudioSnackBar(context, 'الحافظة فارغة حالياً', isError: true);
      return;
    }
    if (append && controller.text.isNotEmpty) {
      controller.text = '${controller.text}\n$pasted';
    } else {
      controller.text = pasted;
    }
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
  }

  static void showStudioSnackBar(
    BuildContext context,
    String message, {
    bool isSuccess = false,
    bool isError = false,
  }) {
    final Color bgColor = isError
        ? const Color(0xFFDC2626)
        : isSuccess
        ? const Color(0xFF059669)
        : const Color(0xFF4F46E5);

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: bgColor.withValues(alpha: 0.94),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : isSuccess
                  ? Icons.check_circle_outline_rounded
                  : Icons.info_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// خلفية متوهجة متحركة تتكيف مع الثيمات الثلاثة
class GlowingStudioBackground extends StatefulWidget {
  final StudioPalette palette;
  final Widget child;

  const GlowingStudioBackground({
    super.key,
    required this.palette,
    required this.child,
  });

  @override
  State<GlowingStudioBackground> createState() =>
      _GlowingStudioBackgroundState();
}

class _GlowingStudioBackgroundState extends State<GlowingStudioBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    // في وضع AMOLED نحافظ على خلفية سوداء خالصة مع توهج خافت جداً
    if (p.mode == AppThemeMode.amoledBlack) {
      return Container(
        color: Colors.black,
        child: Stack(
          children: [
            Positioned(
              top: -120,
              right: -80,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      p.accentPrimary.withValues(alpha: 0.10),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            widget.child,
          ],
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                p.backgroundPrimary,
                Color.lerp(
                      p.backgroundPrimary,
                      p.backgroundSecondary,
                      0.65 + (t * 0.35),
                    ) ??
                    p.backgroundSecondary,
                p.backgroundPrimary,
              ],
            ),
          ),
          child: Stack(
            children: [
              // هالة ضوئية علوية متحركة
              Positioned(
                top: -90 + (t * 40),
                right: -70 + (t * 30),
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        p.accentPrimary.withValues(
                          alpha: p.isDark ? 0.24 : 0.14,
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // هالة ضوئية سفلية ثانوية
              Positioned(
                bottom: -110 + ((1 - t) * 45),
                left: -80 + (t * 35),
                child: Container(
                  width: 340,
                  height: 340,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        p.accentSecondary.withValues(
                          alpha: p.isDark ? 0.18 : 0.12,
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              widget.child,
            ],
          ),
        );
      },
    );
  }
}

/// بطاقة زجاجية حقيقية (Glassmorphism Container) مع تمويه خلفي وحدود مضيئة
class GlassContainer extends StatelessWidget {
  final Widget child;
  final StudioPalette palette;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double blurSigma;
  final Color? customBorderColor;
  final Color? customFillColor;
  final VoidCallback? onTap;

  const GlassContainer({
    super.key,
    required this.child,
    required this.palette,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 22,
    this.blurSigma = 14,
    this.customBorderColor,
    this.customFillColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fill =
        customFillColor ??
        (palette.isDark
            ? Colors.white.withValues(alpha: 0.055)
            : Colors.white.withValues(alpha: 0.78));
    final border = customBorderColor ?? palette.glassBorder;

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: border, width: 1.1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: palette.isDark ? 0.25 : 0.05,
                ),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(borderRadius),
          onTap: onTap,
          child: content,
        ),
      );
    }

    if (margin != null) {
      return Padding(padding: margin!, child: content);
    }
    return content;
  }
}

/// حلقة التقدم الدائرية للهدف اليومي مرسومة بدقة عبر CustomPainter
class DailyGoalRingWidget extends StatelessWidget {
  final double progress; // 0.0 إلى 1.0
  final int minutesRead;
  final int goalMinutes;
  final StudioPalette palette;
  final double size;

  const DailyGoalRingWidget({
    super.key,
    required this.progress,
    required this.minutesRead,
    required this.goalMinutes,
    required this.palette,
    this.size = 112,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 850),
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, _) {
          return CustomPaint(
            painter: _GoalRingPainter(
              progress: animatedValue,
              palette: palette,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$minutesRead',
                    style: GoogleFonts.cairo(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    'من $goalMinutes د',
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GoalRingPainter extends CustomPainter {
  final double progress;
  final StudioPalette palette;

  _GoalRingPainter({required this.progress, required this.palette});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 10.5;
    final radius = (size.width - strokeWidth) / 2;

    // مسار الخلفية
    final trackPaint = Paint()
      ..color = palette.isDark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.black.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      final sweepGradient = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: 3 * math.pi / 2,
        colors: [
          palette.accentSecondary,
          palette.accentPrimary,
          palette.accentSecondary,
        ],
      );

      final progressPaint = Paint()
        ..shader = sweepGradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GoalRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.palette != palette;
  }
}

/// مخطط دقائق القراءة الأسبوعي المرسوم بـ CustomPainter
class WeeklyReadingChart extends StatelessWidget {
  final List<DailyReadingStat> stats;
  final int dailyGoalMinutes;
  final StudioPalette palette;

  const WeeklyReadingChart({
    super.key,
    required this.stats,
    required this.dailyGoalMinutes,
    required this.palette,
  });

  String _arabicDayShort(String dateKey) {
    try {
      final dt = DateTime.parse(dateKey);
      const days = ['إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت', 'أحد'];
      return days[dt.weekday - 1];
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 150,
          width: double.infinity,
          child: CustomPaint(
            painter: _WeeklyBarChartPainter(
              stats: stats,
              dailyGoal: dailyGoalMinutes,
              palette: palette,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: stats.map((s) {
            final isToday = s == stats.last;
            return Expanded(
              child: Text(
                isToday ? 'اليوم' : _arabicDayShort(s.dateKey),
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                  color: isToday ? palette.accentSecondary : palette.textMuted,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _WeeklyBarChartPainter extends CustomPainter {
  final List<DailyReadingStat> stats;
  final int dailyGoal;
  final StudioPalette palette;

  _WeeklyBarChartPainter({
    required this.stats,
    required this.dailyGoal,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (stats.isEmpty) return;

    int maxVal = dailyGoal;
    for (final s in stats) {
      if (s.minutesRead > maxVal) maxVal = s.minutesRead;
    }
    if (maxVal <= 0) maxVal = 30;

    const topPadding = 22.0;
    const bottomPadding = 6.0;
    final chartHeight = size.height - topPadding - bottomPadding;

    // رسم خط الهدف اليومي المتقطع
    final goalRatio = (dailyGoal / maxVal).clamp(0.0, 1.0);
    final goalY = topPadding + chartHeight * (1 - goalRatio);

    final dashPaint = Paint()
      ..color = palette.accentSecondary.withValues(alpha: 0.45)
      ..strokeWidth = 1.2;

    double dashX = 0;
    while (dashX < size.width) {
      canvas.drawLine(
        Offset(dashX, goalY),
        Offset(math.min(dashX + 6, size.width), goalY),
        dashPaint,
      );
      dashX += 11;
    }

    final slotWidth = size.width / stats.length;
    final barWidth = math.min(26.0, slotWidth * 0.46);

    for (int i = 0; i < stats.length; i++) {
      final stat = stats[i];
      final ratio = (stat.minutesRead / maxVal).clamp(0.0, 1.0);
      final barHeight = math.max(6.0, chartHeight * ratio);
      final centerX = slotWidth * i + slotWidth / 2;
      final left = centerX - barWidth / 2;
      final top = topPadding + chartHeight - barHeight;
      final bottom = topPadding + chartHeight;

      // خلفية العمود
      final bgRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, topPadding, left + barWidth, bottom),
        const Radius.circular(8),
      );
      canvas.drawRRect(
        bgRect,
        Paint()
          ..color = palette.isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.black.withValues(alpha: 0.04),
      );

      // العمود الفعلي بتدرج لوني
      final isGoalReached = stat.minutesRead >= dailyGoal;
      final barRect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, top, left + barWidth, bottom),
        const Radius.circular(8),
      );

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isGoalReached
              ? [palette.accentSecondary, palette.accentPrimary]
              : [
                  palette.accentPrimary.withValues(alpha: 0.85),
                  palette.accentGlow.withValues(alpha: 0.45),
                ],
        ).createShader(Rect.fromLTRB(left, top, left + barWidth, bottom));

      canvas.drawRRect(barRect, barPaint);

      // كتابة عدد الدقائق فوق العمود إذا كان أكبر من صفر
      if (stat.minutesRead > 0) {
        final textPainter = TextPainter(
          text: TextSpan(
            text: '${stat.minutesRead}',
            style: GoogleFonts.cairo(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: isGoalReached
                  ? palette.accentSecondary
                  : palette.textSecondary,
            ),
          ),
          textDirection: TextDirection.rtl,
        )..layout();

        textPainter.paint(
          canvas,
          Offset(centerX - textPainter.width / 2, top - textPainter.height - 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WeeklyBarChartPainter oldDelegate) {
    return oldDelegate.stats != stats ||
        oldDelegate.dailyGoal != dailyGoal ||
        oldDelegate.palette != palette;
  }
}

/// شريط أدوات النسخ واللصق السريع لحقول الإدخال
class QuickInputActionBar extends StatelessWidget {
  final TextEditingController controller;
  final StudioPalette palette;
  final VoidCallback? onClear;

  const QuickInputActionBar({
    super.key,
    required this.controller,
    required this.palette,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ActionChipBtn(
          icon: Icons.content_paste_rounded,
          label: 'لصق',
          palette: palette,
          onTap: () => StudioClipboardHelper.pasteIntoController(
            context,
            controller,
            append: true,
          ),
        ),
        const SizedBox(width: 6),
        _ActionChipBtn(
          icon: Icons.copy_rounded,
          label: 'نسخ',
          palette: palette,
          onTap: () {
            if (controller.text.trim().isNotEmpty) {
              StudioClipboardHelper.copyText(context, controller.text);
            }
          },
        ),
        const SizedBox(width: 6),
        _ActionChipBtn(
          icon: Icons.backspace_outlined,
          label: 'مسح',
          palette: palette,
          onTap: () {
            controller.clear();
            onClear?.call();
          },
        ),
      ],
    );
  }
}

class _ActionChipBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final StudioPalette palette;
  final VoidCallback onTap;

  const _ActionChipBtn({
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: palette.accentPrimary.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: palette.accentPrimary.withValues(alpha: 0.28),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: palette.accentSecondary),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تحويل اسم الأيقونة المخزن إلى IconData حقيقي للمجلدات
IconData resolveFolderIcon(String iconName) {
  switch (iconName) {
    case 'school':
      return Icons.school_rounded;
    case 'menu_book':
      return Icons.menu_book_rounded;
    case 'work':
      return Icons.work_rounded;
    case 'science':
      return Icons.science_rounded;
    case 'code':
      return Icons.code_rounded;
    case 'star':
      return Icons.star_rounded;
    case 'lightbulb':
      return Icons.lightbulb_rounded;
    case 'library_books':
      return Icons.library_books_rounded;
    default:
      return Icons.folder_rounded;
  }
}

/// شاشة قارئ الـ PDF الاحترافي المتكامل
class PdfReaderScreen extends StatefulWidget {
  final PdfBook book;
  final KnowledgeStorageEngine storage;
  final int? initialPageOverride;

  const PdfReaderScreen({
    super.key,
    required this.book,
    required this.storage,
    this.initialPageOverride,
  });

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  final PdfViewerController _pdfController = PdfViewerController();

  late int _currentPage;
  late int _totalPages;
  late PdfColorFilter _activeFilter;
  late PdfScrollDirection _scrollDirection;

  bool _isFullScreen = false;
  bool _fileExists = true;
  int _sessionStartPage = 1;

  // متغيرات مؤقت البومودورو والتركيز المدمج
  Timer? _pomodoroTimer;
  bool _isPomodoroRunning = false;
  late int _pomodoroRemainingSeconds;
  int _accumulatedActiveSeconds = 0;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPageOverride ?? widget.book.currentPage;
    _totalPages = widget.book.totalPages;
    _sessionStartPage = _currentPage;
    _activeFilter = widget.storage.settings.defaultPdfFilter;
    _scrollDirection = widget.storage.settings.defaultScrollDirection;
    _pomodoroRemainingSeconds =
        widget.storage.settings.pomodoroDurationMinutes * 60;

    _checkFileAvailability();
  }

  void _checkFileAvailability() {
    final file = File(widget.book.filePath);
    if (!file.existsSync()) {
      setState(() {
        _fileExists = false;
      });
    }
  }

  @override
  void dispose() {
    _pomodoroTimer?.cancel();
    _flushSessionReadingTime();
    if (_isFullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  /// حفظ الدقائق المقروءة عند الإغلاق أو إتمام دورة بومودورو
  Future<void> _flushSessionReadingTime({
    bool completedPomodoro = false,
  }) async {
    final minutes = (_accumulatedActiveSeconds / 60).floor();
    if (minutes > 0) {
      _accumulatedActiveSeconds %= 60;
      final pagesDiff = (_currentPage - _sessionStartPage).abs();
      _sessionStartPage = _currentPage;
      await widget.storage.logReadingMinutes(
        bookId: widget.book.id,
        bookTitle: widget.book.title,
        minutes: minutes,
        pagesCovered: pagesDiff,
        wasPomodoroCompleted: completedPomodoro,
      );
    }
  }

  void _togglePomodoroTimer() {
    if (_isPomodoroRunning) {
      _pomodoroTimer?.cancel();
      setState(() => _isPomodoroRunning = false);
      _flushSessionReadingTime();
    } else {
      setState(() => _isPomodoroRunning = true);
      _pomodoroTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        setState(() {
          _accumulatedActiveSeconds++;
          if (_pomodoroRemainingSeconds > 0) {
            _pomodoroRemainingSeconds--;
          } else {
            // اكتملت دورة البومودورو
            _isPomodoroRunning = false;
            timer.cancel();
            _pomodoroRemainingSeconds =
                widget.storage.settings.pomodoroDurationMinutes * 60;
            _flushSessionReadingTime(completedPomodoro: true);
            StudioClipboardHelper.showStudioSnackBar(
              context,
              'أحسنت! أتممت جلسة تركيز كاملة وتم تحديث إحصائياتك.',
              isSuccess: true,
            );
          }
        });
      });
    }
  }

  void _resetPomodoroTimer() {
    _pomodoroTimer?.cancel();
    _flushSessionReadingTime();
    setState(() {
      _isPomodoroRunning = false;
      _pomodoroRemainingSeconds =
          widget.storage.settings.pomodoroDurationMinutes * 60;
    });
  }

  String _formatCountdown(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _toggleFullScreen() {
    setState(() {
      _isFullScreen = !_isFullScreen;
    });
    if (_isFullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _jumpToPage(int pageNumber) async {
    if (_totalPages <= 0) return;
    final target = pageNumber.clamp(1, _totalPages);
    if (_pdfController.isReady) {
      await _pdfController.goToPage(pageNumber: target);
    }
    setState(() {
      _currentPage = target;
    });
  }

  /// مصفوفة الألوان الخاصة بالفلاتر البصرية الأربعة
  ColorFilter? _buildVisualColorFilter() {
    switch (_activeFilter) {
      case PdfColorFilter.normal:
        return null;
      case PdfColorFilter.darkInverted:
        // عكس الألوان للقراءة الليلية المريحة
        return const ColorFilter.matrix(<double>[
          -1,
          0,
          0,
          0,
          255,
          0,
          -1,
          0,
          0,
          255,
          0,
          0,
          -1,
          0,
          255,
          0,
          0,
          0,
          1,
          0,
        ]);
      case PdfColorFilter.sepiaEyeCare:
        // فلتر دافئ لحماية العين وتقليل الضوء الأزرق
        return const ColorFilter.matrix(<double>[
          0.95,
          0.05,
          0.0,
          0,
          12,
          0.02,
          0.88,
          0.02,
          0,
          6,
          0.0,
          0.04,
          0.72,
          0,
          -8,
          0,
          0,
          0,
          1,
          0,
        ]);
      case PdfColorFilter.highContrast:
        // تباين حاد للنصوص الباهتة
        return const ColorFilter.matrix(<double>[
          1.45,
          0,
          0,
          0,
          -45,
          0,
          1.45,
          0,
          0,
          -45,
          0,
          0,
          1.45,
          0,
          -45,
          0,
          0,
          0,
          1,
          0,
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.storage,
      builder: (context, _) {
        final palette = StudioPalette.fromMode(
          widget.storage.settings.themeMode,
        );
        final currentPageNotes = widget.storage.getNotesForPage(
          widget.book.id,
          _currentPage,
        );
        final isBookmarked = widget.storage.isPageBookmarked(
          widget.book.id,
          _currentPage,
        );

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: _activeFilter == PdfColorFilter.darkInverted
                ? Colors.black
                : palette.backgroundPrimary,
            body: Stack(
              children: [
                // 1. منطقة عرض ملف الـ PDF مع الفلتر البصري
                Positioned.fill(
                  child: _fileExists
                      ? _buildPdfViewerLayer(palette)
                      : _buildMissingFileView(palette),
                ),

                // 2. شريط الأدوات العلوي (يختفي في وضع ملء الشاشة)
                if (!_isFullScreen)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _buildTopControlBar(palette, isBookmarked),
                  ),

                // 3. الشارة الذكية العائمة (Floating Glass Pill) عند وجود ملاحظات في الصفحة الحالية
                if (!_isFullScreen &&
                    widget.storage.settings.showSmartNotePill &&
                    currentPageNotes.isNotEmpty)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 74,
                    left: 16,
                    right: 16,
                    child: Center(
                      child: _buildSmartNotePill(palette, currentPageNotes),
                    ),
                  ),

                // 4. زر الخروج من ملء الشاشة عند تفعيله
                if (_isFullScreen)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 12,
                    left: 16,
                    child: GlassContainer(
                      palette: palette,
                      borderRadius: 30,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      onTap: _toggleFullScreen,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.fullscreen_exit_rounded,
                            color: palette.accentSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'إنهاء ملء الشاشة',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 5. شريط التحكم السفلي (التمرير السريع، القفز، الملاحظات، الفلاتر، البومودورو)
                if (!_isFullScreen && _fileExists)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: _buildBottomControlDock(palette),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPdfViewerLayer(StudioPalette palette) {
    final viewer = PdfViewer.file(
      widget.book.filePath,
      controller: _pdfController,
      params: PdfViewerParams(
        backgroundColor: Colors.transparent,
        layoutStrategy: SequentialPagesLayout(
          scrollDirection: _scrollDirection == PdfScrollDirection.horizontal
              ? Axis.horizontal
              : Axis.vertical,
          margin: 12,
          spacing: 12,
        ),
        onViewerReady: (document, controller) async {
          if (!mounted) return;
          setState(() {
            _totalPages = document.pages.length;
          });
          final target = _currentPage.clamp(1, _totalPages);
          if (target > 1) {
            await controller.goToPage(pageNumber: target);
          }
          await widget.storage.updateBookProgress(
            bookId: widget.book.id,
            currentPage: target,
            totalPages: _totalPages,
          );
        },
        onPageChanged: (pageNumber) {
          if (pageNumber == null || !mounted) return;
          setState(() {
            _currentPage = pageNumber;
          });
          widget.storage.updateBookProgress(
            bookId: widget.book.id,
            currentPage: pageNumber,
            totalPages: _totalPages,
          );
        },
        loadingBannerBuilder: (context, bytesDownloaded, totalBytes) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: palette.accentSecondary),
                const SizedBox(height: 12),
                Text(
                  'جاري تجهيز صفحات المستند...',
                  style: GoogleFonts.cairo(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        },
        errorBannerBuilder: (context, error, stackTrace, documentRef) {
          return Center(
            child: GlassContainer(
              palette: palette,
              margin: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.broken_image_rounded,
                    color: palette.danger,
                    size: 44,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'تعذر عرض ملف الـ PDF',
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    final colorFilter = _buildVisualColorFilter();
    if (colorFilter != null) {
      return ColorFiltered(colorFilter: colorFilter, child: viewer);
    }
    return viewer;
  }

  Widget _buildMissingFileView(StudioPalette palette) {
    return Center(
      child: GlassContainer(
        palette: palette,
        margin: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_off_rounded, color: palette.warning, size: 52),
            const SizedBox(height: 12),
            Text(
              'الملف غير موجود في المسار المحفوظ',
              style: GoogleFonts.cairo(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'ربما تم نقل الملف أو حذفه من ذاكرة الجهاز:\n${widget.book.filePath}',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(fontSize: 12, color: palette.textMuted),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('العودة للمكتبة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopControlBar(StudioPalette palette, bool isBookmarked) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: GlassContainer(
          palette: palette,
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'رجوع',
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: palette.textPrimary,
                  size: 19,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    Text(
                      'صفحة $_currentPage من $_totalPages (${widget.book.progressPercentage}%)',
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.accentSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // زر مؤقت التركيز / البومودورو المصغر
              InkWell(
                onTap: () => _showPomodoroSheet(palette),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _isPomodoroRunning
                        ? palette.success.withValues(alpha: 0.22)
                        : palette.accentPrimary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _isPomodoroRunning
                          ? palette.success
                          : palette.accentPrimary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isPomodoroRunning
                            ? Icons.timer_rounded
                            : Icons.timer_outlined,
                        size: 16,
                        color: _isPomodoroRunning
                            ? palette.success
                            : palette.accentSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatCountdown(_pomodoroRemainingSeconds),
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              // زر الإشارة المرجعية للصفحة الحالية
              IconButton(
                tooltip: 'إشارة مرجعية',
                onPressed: () => _showBookmarkDialog(palette),
                icon: Icon(
                  isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isBookmarked
                      ? palette.accentSecondary
                      : palette.textPrimary,
                ),
              ),
              // زر ملء الشاشة
              IconButton(
                tooltip: 'ملء الشاشة',
                onPressed: _toggleFullScreen,
                icon: Icon(
                  Icons.fullscreen_rounded,
                  color: palette.textPrimary,
                  size: 22,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// الشارة الذكية العائمة (Floating Glass Pill) عند وجود ملاحظات محفوظة للصفحة
  Widget _buildSmartNotePill(StudioPalette palette, List<StudyNote> pageNotes) {
    return GlassContainer(
      palette: palette,
      borderRadius: 30,
      customBorderColor: palette.accentSecondary.withValues(alpha: 0.7),
      customFillColor: palette.surfaceCard.withValues(alpha: 0.88),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      onTap: () => _showBookNotesDrawer(palette, filterCurrentPageOnly: true),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: palette.accentSecondary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.lightbulb_rounded, color: palette.warning, size: 17),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              pageNotes.length == 1
                  ? 'ملاحظة محفوظة: ${pageNotes.first.title}'
                  : 'لديك ${pageNotes.length} ملاحظات في هذه الصفحة (اضغط للعرض)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_left_rounded,
            color: palette.accentSecondary,
            size: 18,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControlDock(StudioPalette palette) {
    final allBookNotesCount = widget.storage
        .getNotesForBook(widget.book.id)
        .length;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: GlassContainer(
          palette: palette,
          borderRadius: 22,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // شريط التمرير السريع + زر القفز المباشر برقم الصفحة
              Row(
                children: [
                  InkWell(
                    onTap: () => _showJumpToPageDialog(palette),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accentPrimary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.tag_rounded,
                            size: 14,
                            color: palette.accentSecondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '$_currentPage / $_totalPages',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: palette.accentSecondary,
                        inactiveTrackColor: palette.textMuted.withValues(
                          alpha: 0.25,
                        ),
                        thumbColor: palette.accentPrimary,
                        overlayColor: palette.accentPrimary.withValues(
                          alpha: 0.2,
                        ),
                        trackHeight: 4,
                      ),
                      child: Slider(
                        value: _currentPage
                            .clamp(1, math.max(1, _totalPages))
                            .toDouble(),
                        min: 1,
                        max: math.max(1, _totalPages).toDouble(),
                        onChanged: (val) {
                          setState(() => _currentPage = val.round());
                        },
                        onChangeEnd: (val) {
                          _jumpToPage(val.round());
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // صف الأدوات السريعة
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _DockActionButton(
                    icon: Icons.note_add_rounded,
                    label: 'تدوين ملاحظة',
                    palette: palette,
                    isHighlighted: true,
                    onTap: () => _showAddOrEditNoteDialog(palette),
                  ),
                  _DockActionButton(
                    icon: Icons.sticky_note_2_rounded,
                    label: 'الملاحظات ($allBookNotesCount)',
                    palette: palette,
                    onTap: () => _showBookNotesDrawer(palette),
                  ),
                  _DockActionButton(
                    icon: Icons.bookmarks_rounded,
                    label: 'العلامات',
                    palette: palette,
                    onTap: () => _showBookmarksListSheet(palette),
                  ),
                  _DockActionButton(
                    icon: Icons.palette_rounded,
                    label: 'المظهر والفلتر',
                    palette: palette,
                    onTap: () => _showDisplayFiltersSheet(palette),
                  ),
                  _DockActionButton(
                    icon: Icons.format_quote_rounded,
                    label: 'حفظ اقتباس',
                    palette: palette,
                    onTap: () => _showSaveQuoteDialog(palette),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// نافذة القفز المباشر إلى رقم صفحة محدد
  void _showJumpToPageDialog(StudioPalette palette) {
    final controller = TextEditingController(text: '$_currentPage');
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('الانتقال السريع لصفحة'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'أدخل رقم الصفحة المطلوبة (من 1 إلى $_totalPages):',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                autofocus: true,
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
                decoration: const InputDecoration(hintText: 'رقم الصفحة'),
                onSubmitted: (val) {
                  final parsed = int.tryParse(val.trim());
                  if (parsed != null) {
                    Navigator.pop(ctx);
                    _jumpToPage(parsed);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                if (parsed != null) {
                  Navigator.pop(ctx);
                  _jumpToPage(parsed);
                }
              },
              child: const Text('انتقال'),
            ),
          ],
        ),
      ),
    );
  }

  /// نافذة إعدادات الفلاتر البصرية واتجاه التمرير (أفقي / رأسي)
  void _showDisplayFiltersSheet(StudioPalette palette) {
    showModalBottomSheet(
      context: context,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إعدادات العرض والفلاتر البصرية',
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'طريقة تقليب الصفحات:',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SelectableOptionTile(
                          title: 'تمرير رأسي',
                          icon: Icons.swap_vert_rounded,
                          isSelected:
                              _scrollDirection == PdfScrollDirection.vertical,
                          palette: palette,
                          onTap: () {
                            setState(
                              () => _scrollDirection =
                                  PdfScrollDirection.vertical,
                            );
                            setModalState(() {});
                            widget.storage.updateDefaultReaderPreferences(
                              scrollDirection: PdfScrollDirection.vertical,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SelectableOptionTile(
                          title: 'تقليب أفقي كالكتاب',
                          icon: Icons.menu_book_rounded,
                          isSelected:
                              _scrollDirection == PdfScrollDirection.horizontal,
                          palette: palette,
                          onTap: () {
                            setState(
                              () => _scrollDirection =
                                  PdfScrollDirection.horizontal,
                            );
                            setModalState(() {});
                            widget.storage.updateDefaultReaderPreferences(
                              scrollDirection: PdfScrollDirection.horizontal,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'الفلاتر البصرية لحماية العين:',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: 2.8,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: [
                      _SelectableOptionTile(
                        title: 'عادي (أصلي)',
                        icon: Icons.wb_sunny_outlined,
                        isSelected: _activeFilter == PdfColorFilter.normal,
                        palette: palette,
                        onTap: () {
                          setState(() => _activeFilter = PdfColorFilter.normal);
                          setModalState(() {});
                          widget.storage.updateDefaultReaderPreferences(
                            filter: PdfColorFilter.normal,
                          );
                        },
                      ),
                      _SelectableOptionTile(
                        title: 'ليلي عاكس',
                        icon: Icons.dark_mode_rounded,
                        isSelected:
                            _activeFilter == PdfColorFilter.darkInverted,
                        palette: palette,
                        onTap: () {
                          setState(
                            () => _activeFilter = PdfColorFilter.darkInverted,
                          );
                          setModalState(() {});
                          widget.storage.updateDefaultReaderPreferences(
                            filter: PdfColorFilter.darkInverted,
                          );
                        },
                      ),
                      _SelectableOptionTile(
                        title: 'حماية العين Sepia',
                        icon: Icons.remove_red_eye_rounded,
                        isSelected:
                            _activeFilter == PdfColorFilter.sepiaEyeCare,
                        palette: palette,
                        onTap: () {
                          setState(
                            () => _activeFilter = PdfColorFilter.sepiaEyeCare,
                          );
                          setModalState(() {});
                          widget.storage.updateDefaultReaderPreferences(
                            filter: PdfColorFilter.sepiaEyeCare,
                          );
                        },
                      ),
                      _SelectableOptionTile(
                        title: 'تباين عالي',
                        icon: Icons.contrast_rounded,
                        isSelected:
                            _activeFilter == PdfColorFilter.highContrast,
                        palette: palette,
                        onTap: () {
                          setState(
                            () => _activeFilter = PdfColorFilter.highContrast,
                          );
                          setModalState(() {});
                          widget.storage.updateDefaultReaderPreferences(
                            filter: PdfColorFilter.highContrast,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// نافذة إضافة أو تعديل ملاحظة معرفية مرتبطة بالصفحة الحالية
  void _showAddOrEditNoteDialog(StudioPalette palette, {StudyNote? existing}) {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');
    final questionCtrl = TextEditingController(
      text: existing?.questionPrompt ?? '',
    );
    int selectedColor = existing?.highlightColorValue ?? 0xFFFFD54F;

    final colorOptions = [
      0xFFFFD54F, // ذهبي
      0xFF00E5FF, // سماوي
      0xFF69F0AE, // زمردي
      0xFFFF80AB, // وردي
      0xFFB388FF, // بنفسجي
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          existing == null
                              ? 'إضافة ملاحظة (صفحة $_currentPage)'
                              : 'تعديل الملاحظة (صفحة ${existing.pageNumber})',
                          style: GoogleFonts.cairo(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                        QuickInputActionBar(
                          controller: contentCtrl,
                          palette: palette,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'عنوان الفكرة أو الملاحظة',
                        prefixIcon: Icon(Icons.title_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: contentCtrl,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'تفاصيل الملاحظة أو الشرح',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: questionCtrl,
                      decoration: const InputDecoration(
                        labelText:
                            'سؤال مراجعة اختياري (لوضع الاختبار Flashcard)',
                        prefixIcon: Icon(Icons.quiz_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          'لون التمييز:',
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        ...colorOptions.map((c) {
                          final isSelected = selectedColor == c;
                          return GestureDetector(
                            onTap: () => setModalState(() => selectedColor = c),
                            child: Container(
                              margin: const EdgeInsets.only(left: 8),
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(c),
                                shape: BoxShape.circle,
                                border: isSelected
                                    ? Border.all(
                                        color: palette.textPrimary,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          if (contentCtrl.text.trim().isEmpty &&
                              titleCtrl.text.trim().isEmpty) {
                            StudioClipboardHelper.showStudioSnackBar(
                              context,
                              'يرجى كتابة عنوان أو محتوى للملاحظة',
                              isError: true,
                            );
                            return;
                          }
                          if (existing == null) {
                            await widget.storage.addNote(
                              bookId: widget.book.id,
                              bookTitle: widget.book.title,
                              pageNumber: _currentPage,
                              title: titleCtrl.text,
                              content: contentCtrl.text,
                              questionPrompt: questionCtrl.text,
                              highlightColorValue: selectedColor,
                            );
                          } else {
                            await widget.storage.updateNote(
                              existing.copyWith(
                                title: titleCtrl.text.trim(),
                                content: contentCtrl.text.trim(),
                                questionPrompt: questionCtrl.text.trim(),
                                highlightColorValue: selectedColor,
                              ),
                            );
                          }
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          StudioClipboardHelper.showStudioSnackBar(
                            context,
                            existing == null
                                ? 'تم حفظ الملاحظة بنجاح'
                                : 'تم تحديث الملاحظة',
                            isSuccess: true,
                          );
                        },
                        icon: const Icon(Icons.check_rounded),
                        label: Text(
                          existing == null ? 'حفظ الملاحظة' : 'حفظ التعديلات',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// لوحة الملاحظات التفاعلية داخل القارئ (مرتبة برقم الصفحة، قفز فوري، تعديل، حذف، نسخ)
  void _showBookNotesDrawer(
    StudioPalette palette, {
    bool filterCurrentPageOnly = false,
  }) {
    bool onlyThisPage = filterCurrentPageOnly;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final notesList = onlyThisPage
              ? widget.storage.getNotesForPage(widget.book.id, _currentPage)
              : widget.storage.getNotesForBook(widget.book.id);

          return Directionality(
            textDirection: TextDirection.rtl,
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.65,
              maxChildSize: 0.9,
              minChildSize: 0.4,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'ملاحظات الكتاب (${notesList.length})',
                              style: GoogleFonts.cairo(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          FilterChip(
                            label: Text(
                              'صفحة $_currentPage فقط',
                              style: GoogleFonts.cairo(fontSize: 12),
                            ),
                            selected: onlyThisPage,
                            onSelected: (val) =>
                                setModalState(() => onlyThisPage = val),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _showAddOrEditNoteDialog(palette);
                            },
                            icon: Icon(
                              Icons.add_circle_rounded,
                              color: palette.accentSecondary,
                              size: 28,
                            ),
                          ),
                        ],
                      ),
                      const Divider(),
                      Expanded(
                        child: notesList.isEmpty
                            ? Center(
                                child: Text(
                                  'لا توجد ملاحظات مسجلة هنا بعد.',
                                  style: GoogleFonts.cairo(
                                    color: palette.textMuted,
                                  ),
                                ),
                              )
                            : ListView.builder(
                                controller: scrollController,
                                itemCount: notesList.length,
                                itemBuilder: (_, index) {
                                  final note = notesList[index];
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: palette.isDark
                                          ? Colors.white.withValues(alpha: 0.05)
                                          : Colors.black.withValues(
                                              alpha: 0.03,
                                            ),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border(
                                        right: BorderSide(
                                          color: Color(
                                            note.highlightColorValue,
                                          ),
                                          width: 4,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            InkWell(
                                              onTap: () {
                                                Navigator.pop(ctx);
                                                _jumpToPage(note.pageNumber);
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: palette.accentPrimary
                                                      .withValues(alpha: 0.2),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  'صفحة ${note.pageNumber} ↗',
                                                  style: GoogleFonts.cairo(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color:
                                                        palette.accentSecondary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                note.title,
                                                style: GoogleFonts.cairo(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: palette.textPrimary,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'نسخ',
                                              iconSize: 18,
                                              onPressed: () =>
                                                  StudioClipboardHelper.copyText(
                                                    context,
                                                    '${note.title}\n${note.content}',
                                                  ),
                                              icon: Icon(
                                                Icons.copy_rounded,
                                                color: palette.textMuted,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'تعديل',
                                              iconSize: 18,
                                              onPressed: () {
                                                Navigator.pop(ctx);
                                                _showAddOrEditNoteDialog(
                                                  palette,
                                                  existing: note,
                                                );
                                              },
                                              icon: Icon(
                                                Icons.edit_rounded,
                                                color: palette.accentSecondary,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'حذف',
                                              iconSize: 18,
                                              onPressed: () async {
                                                await widget.storage.deleteNote(
                                                  note.id,
                                                );
                                                setModalState(() {});
                                              },
                                              icon: Icon(
                                                Icons.delete_outline_rounded,
                                                color: palette.danger,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (note.content.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            note.content,
                                            style: GoogleFonts.cairo(
                                              fontSize: 13,
                                              color: palette.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  /// إضافة إشارة مرجعية مخصصة للصفحة الحالية
  void _showBookmarkDialog(StudioPalette palette) {
    final existingList = widget.storage
        .getBookmarksForBook(widget.book.id)
        .where((b) => b.pageNumber == _currentPage)
        .toList();
    final existing = existingList.isNotEmpty ? existingList.first : null;
    final labelCtrl = TextEditingController(
      text: existing?.label ?? 'نقطة توقف - صفحة $_currentPage',
    );

    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('إشارة مرجعية - صفحة $_currentPage'),
          content: TextField(
            controller: labelCtrl,
            decoration: const InputDecoration(
              labelText: 'تسمية الإشارة المرجعية',
              prefixIcon: Icon(Icons.bookmark_add_rounded),
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () async {
                  await widget.storage.deleteBookmark(existing.id);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  StudioClipboardHelper.showStudioSnackBar(
                    ctx,
                    'تمت إزالة الإشارة المرجعية',
                  );
                },
                child: Text(
                  'حذف العلامة',
                  style: TextStyle(color: palette.danger),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () async {
                await widget.storage.addOrUpdateBookmark(
                  bookId: widget.book.id,
                  pageNumber: _currentPage,
                  label: labelCtrl.text,
                );
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                StudioClipboardHelper.showStudioSnackBar(
                  ctx,
                  'تم حفظ الإشارة المرجعية بنجاح',
                  isSuccess: true,
                );
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  /// عرض قائمة الإشارات المرجعية للكتاب والقفز الفوري لها
  void _showBookmarksListSheet(StudioPalette palette) {
    showModalBottomSheet(
      context: context,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final bookmarks = widget.storage.getBookmarksForBook(widget.book.id);
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'الإشارات المرجعية (${bookmarks.length})',
                        style: GoogleFonts.cairo(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _showBookmarkDialog(palette);
                        },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('إضافة الحالية'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (bookmarks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'لم تقم بإضافة أي إشارات مرجعية لهذا الكتاب بعد.',
                          style: GoogleFonts.cairo(color: palette.textMuted),
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: bookmarks.length,
                        itemBuilder: (_, idx) {
                          final bm = bookmarks[idx];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: palette.accentSecondary
                                  .withValues(alpha: 0.2),
                              child: Text(
                                '${bm.pageNumber}',
                                style: GoogleFonts.cairo(
                                  fontWeight: FontWeight.w800,
                                  color: palette.accentSecondary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            title: Text(
                              bm.label,
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'صفحة ${bm.pageNumber}',
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: palette.danger,
                              ),
                              onPressed: () async {
                                await widget.storage.deleteBookmark(bm.id);
                                setModalState(() {});
                              },
                            ),
                            onTap: () {
                              Navigator.pop(ctx);
                              _jumpToPage(bm.pageNumber);
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// نافذة حفظ اقتباس مميز من الصفحة الحالية
  void _showSaveQuoteDialog(StudioPalette palette) {
    final quoteCtrl = TextEditingController();
    final reflectionCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'حفظ اقتباس من صفحة $_currentPage',
                    style: GoogleFonts.cairo(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                  QuickInputActionBar(controller: quoteCtrl, palette: palette),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quoteCtrl,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'نص الاقتباس (يمكنك لصقه هنا)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reflectionCtrl,
                decoration: const InputDecoration(
                  labelText: 'تأمل أو تعليق شخصي (اختياري)',
                  prefixIcon: Icon(Icons.psychology_alt_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    if (quoteCtrl.text.trim().isEmpty) {
                      StudioClipboardHelper.showStudioSnackBar(
                        context,
                        'يرجى إدخال نص الاقتباس أولاً',
                        isError: true,
                      );
                      return;
                    }
                    await widget.storage.addQuote(
                      bookId: widget.book.id,
                      bookTitle: widget.book.title,
                      authorName: widget.book.author,
                      pageNumber: _currentPage,
                      quoteText: quoteCtrl.text,
                      personalReflection: reflectionCtrl.text,
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    StudioClipboardHelper.showStudioSnackBar(
                      ctx,
                      'تم حفظ الاقتباس في أرشيفك المعرفي',
                      isSuccess: true,
                    );
                  },
                  icon: const Icon(Icons.format_quote_rounded),
                  label: const Text('حفظ الاقتباس'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// نافذة التحكم بمؤقت التركيز (Pomodoro) داخل القارئ
  void _showPomodoroSheet(StudioPalette palette) {
    showModalBottomSheet(
      context: context,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'مؤقت القراءة والتركيز العميق',
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'تُحتسب كل دقيقة قراءة تلقائياً ضمن هدفك اليومي وسجل الكتاب',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentPrimary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: palette.accentSecondary.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      _formatCountdown(_pomodoroRemainingSeconds),
                      style: GoogleFonts.cairo(
                        fontSize: 42,
                        fontWeight: FontWeight.w800,
                        color: palette.accentSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          _togglePomodoroTimer();
                          setModalState(() {});
                        },
                        icon: Icon(
                          _isPomodoroRunning
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          _isPomodoroRunning ? 'إيقاف مؤقت' : 'بدء الجلسة',
                        ),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          _resetPomodoroTimer();
                          setModalState(() {});
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('إعادة ضبط'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DockActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final StudioPalette palette;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _DockActionButton({
    required this.icon,
    required this.label,
    required this.palette,
    this.isHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 21,
              color: isHighlighted
                  ? palette.accentSecondary
                  : palette.textPrimary,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 10,
                fontWeight: isHighlighted ? FontWeight.w800 : FontWeight.w600,
                color: isHighlighted
                    ? palette.accentSecondary
                    : palette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectableOptionTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isSelected;
  final StudioPalette palette;
  final VoidCallback onTap;

  const _SelectableOptionTile({
    required this.title,
    required this.icon,
    required this.isSelected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? palette.accentPrimary.withValues(alpha: 0.24)
              : (palette.isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? palette.accentSecondary : palette.glassBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? palette.accentSecondary : palette.textMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// شاشة مركز الأدوات والذكاء الإنتاجي
class ToolsAndConvertersScreen extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const ToolsAndConvertersScreen({
    super.key,
    required this.storage,
    required this.palette,
  });

  @override
  State<ToolsAndConvertersScreen> createState() =>
      _ToolsAndConvertersScreenState();
}

class _ToolsAndConvertersScreenState extends State<ToolsAndConvertersScreen> {
  int _selectedToolIndex = 0;

  final List<_ToolTabMeta> _tabs = const [
    _ToolTabMeta(
      title: 'نص عربي إلى PDF',
      icon: Icons.article_rounded,
      subtitle: 'رسم النصوص العربية بدقة متناهية وتقسيم تلقائي للصفحات',
    ),
    _ToolTabMeta(
      title: 'صور إلى PDF',
      icon: Icons.collections_rounded,
      subtitle: 'دمج وترتيب الصور في ملف A4 مع التحكم بالهوامش',
    ),
    _ToolTabMeta(
      title: 'حاسبة الختم',
      icon: Icons.calculate_rounded,
      subtitle: 'تخطيط جدول القراءة اليومي لإتمام الكتب في موعدها',
    ),
    _ToolTabMeta(
      title: 'بطاقة اقتباس PNG',
      icon: Icons.auto_awesome_rounded,
      subtitle: 'تصميم وتصدير بطاقات اقتباسات فنية عالية الدقة',
    ),
    _ToolTabMeta(
      title: 'النسخ الاحتياطي',
      icon: Icons.cloud_sync_rounded,
      subtitle: 'تصدير واستعادة كاملة لبياناتك وملاحظاتك بصيغة JSON/TXT',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'استوديو الأدوات والذكاء الإنتاجي',
                style: GoogleFonts.cairo(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              Text(
                _tabs[_selectedToolIndex].subtitle,
                style: GoogleFonts.cairo(fontSize: 12, color: p.textMuted),
              ),
            ],
          ),
        ),
        // شريط التنقل الأفقي بين الأدوات الخمس
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _tabs.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final tab = _tabs[index];
              final isSelected = _selectedToolIndex == index;
              return InkWell(
                onTap: () => setState(() => _selectedToolIndex = index),
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: isSelected
                        ? LinearGradient(
                            colors: [p.accentPrimary, p.accentGlow],
                          )
                        : null,
                    color: isSelected
                        ? null
                        : (p.isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : Colors.black.withValues(alpha: 0.05)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? p.accentSecondary : p.glassBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        tab.icon,
                        size: 17,
                        color: isSelected ? Colors.white : p.accentSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        tab.title,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? Colors.white : p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: IndexedStack(
            index: _selectedToolIndex,
            children: [
              _ArabicTextToPdfTool(storage: widget.storage, palette: p),
              _ImagesToPdfTool(storage: widget.storage, palette: p),
              _ReadingPlanCalculatorTool(storage: widget.storage, palette: p),
              _QuoteCardGeneratorTool(storage: widget.storage, palette: p),
              _BackupAndRestoreTool(storage: widget.storage, palette: p),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolTabMeta {
  final String title;
  final IconData icon;
  final String subtitle;

  const _ToolTabMeta({
    required this.title,
    required this.icon,
    required this.subtitle,
  });
}

// ============================================================================
// 1. أداة تحويل النصوص العربية الطويلة إلى PDF متعدد الصفحات عبر PictureRecorder
// ============================================================================

class _ArabicTextToPdfTool extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const _ArabicTextToPdfTool({required this.storage, required this.palette});

  @override
  State<_ArabicTextToPdfTool> createState() => _ArabicTextToPdfToolState();
}

class _ArabicTextToPdfToolState extends State<_ArabicTextToPdfTool> {
  final TextEditingController _docTitleCtrl = TextEditingController(
    text: 'مذكرة معرفية',
  );
  final TextEditingController _bodyCtrl = TextEditingController();

  double _fontSize = 36.0; // حجم الخط على لوحة الرسم عالية الدقة
  double _lineHeight = 1.65;
  bool _addPageNumbers = true;
  bool _addToLibraryAutomatically = true;
  bool _isGenerating = false;

  @override
  void dispose() {
    _docTitleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  /// تقسيم النص العربي الطويل ورسم كل صفحة كصورة عالية الدقة باستخدام TextPainter و PictureRecorder
  Future<void> _generateArabicPdf() async {
    final rawText = _bodyCtrl.text.trim();
    if (rawText.isEmpty) {
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'يرجى إدخال أو لصق النص العربي المراد تحويله أولاً',
        isError: true,
      );
      return;
    }

    setState(() => _isGenerating = true);

    try {
      // أبعاد صفحة A4 بدقة عالية للرسم (1240x1754 بكسل ≈ 150 DPI حاد جداً)
      const double pageWidth = 1240.0;
      const double pageHeight = 1754.0;
      const double margin = 95.0;
      const double contentWidth = pageWidth - (margin * 2);
      const double headerSpace = 110.0;
      const double footerSpace = 80.0;
      const double maxContentHeight =
          pageHeight - (margin * 2) - headerSpace - footerSpace;

      final titleText = _docTitleCtrl.text.trim().isEmpty
          ? 'مستند عربي'
          : _docTitleCtrl.text.trim();

      final baseStyle = GoogleFonts.cairo(
        fontSize: _fontSize,
        height: _lineHeight,
        color: const Color(0xFF111827),
        fontWeight: FontWeight.w500,
      );

      final titleStyle = GoogleFonts.cairo(
        fontSize: _fontSize + 10,
        fontWeight: FontWeight.w800,
        color: const Color(0xFF311068),
      );

      // تقسيم النص إلى فقرات وأسطر مناسبة لارتفاع الصفحة بدقة باستخدام TextPainter
      final List<String> pageChunks = _paginateTextWithPainter(
        fullText: rawText,
        style: baseStyle,
        maxWidth: contentWidth,
        maxHeightFirstPage: maxContentHeight - 40,
        maxHeightOtherPages: maxContentHeight,
      );

      final pdfDoc = pw.Document();

      for (int pageIdx = 0; pageIdx < pageChunks.length; pageIdx++) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(
          recorder,
          const Rect.fromLTWH(0, 0, pageWidth, pageHeight),
        );

        // خلفية بيضاء نقية للصفحة
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, pageWidth, pageHeight),
          Paint()..color = const Color(0xFFFFFFFF),
        );

        // إطار زخرفي خفيف للصفحة
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(45, 45, pageWidth - 90, pageHeight - 90),
            const Radius.circular(18),
          ),
          Paint()
            ..color = const Color(0xFFDDD6FE)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );

        double currentY = margin;

        // ترويسة الصفحة الأولى بالعنوان الرئيسي
        if (pageIdx == 0) {
          final titlePainter = TextPainter(
            text: TextSpan(text: titleText, style: titleStyle),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
          )..layout(maxWidth: contentWidth);

          titlePainter.paint(
            canvas,
            Offset(pageWidth - margin - titlePainter.width, currentY),
          );
          currentY += titlePainter.height + 16;

          // خط فاصل أنيق تحت العنوان
          canvas.drawLine(
            Offset(margin, currentY),
            Offset(pageWidth - margin, currentY),
            Paint()
              ..color = const Color(0xFF7C3AED)
              ..strokeWidth = 3,
          );
          currentY += 28;
        } else {
          // ترويسة مصغرة للصفحات التالية
          final subHeaderPainter = TextPainter(
            text: TextSpan(
              text: titleText,
              style: GoogleFonts.cairo(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF6B7280),
              ),
            ),
            textDirection: TextDirection.rtl,
          )..layout(maxWidth: contentWidth);

          subHeaderPainter.paint(
            canvas,
            Offset(pageWidth - margin - subHeaderPainter.width, currentY),
          );
          currentY += subHeaderPainter.height + 22;
        }

        // رسم محتوى النص العربي المتصل لهذه الصفحة
        final bodyPainter = TextPainter(
          text: TextSpan(text: pageChunks[pageIdx], style: baseStyle),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
        )..layout(maxWidth: contentWidth);

        bodyPainter.paint(
          canvas,
          Offset(pageWidth - margin - bodyPainter.width, currentY),
        );

        // ترقيم الصفحات في الأسفل
        if (_addPageNumbers) {
          final footerPainter = TextPainter(
            text: TextSpan(
              text: 'صفحة ${pageIdx + 1} من ${pageChunks.length}',
              style: GoogleFonts.cairo(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF6B7280),
              ),
            ),
            textDirection: TextDirection.rtl,
          )..layout();

          footerPainter.paint(
            canvas,
            Offset(
              (pageWidth - footerPainter.width) / 2,
              pageHeight - margin + 12,
            ),
          );
        }

        final picture = recorder.endRecording();
        final ui.Image renderedImage = await picture.toImage(
          pageWidth.toInt(),
          pageHeight.toInt(),
        );
        final ByteData? pngBytes = await renderedImage.toByteData(
          format: ui.ImageByteFormat.png,
        );

        if (pngBytes != null) {
          final pwImage = pw.MemoryImage(pngBytes.buffer.asUint8List());
          pdfDoc.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: pw.EdgeInsets.zero,
              build: (pw.Context ctx) =>
                  pw.Center(child: pw.Image(pwImage, fit: pw.BoxFit.contain)),
            ),
          );
        }
      }

      final dir = await getApplicationDocumentsDirectory();
      final safeName = titleText.replaceAll(
        RegExp(r'[^\w\u0600-\u06FF]+'),
        '_',
      );
      final filePath =
          '${dir.path}/${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File(filePath);
      await file.writeAsBytes(await pdfDoc.save());

      if (_addToLibraryAutomatically) {
        await widget.storage.addBook(
          title: titleText,
          filePath: filePath,
          totalPages: pageChunks.length,
          author: 'منشأ بواسطة الاستوديو',
        );
      }

      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'تم إنشاء ملف PDF عربي من ${pageChunks.length} صفحة وحفظه في مكتبتك!',
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'حدث خطأ أثناء توليد الملف: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  /// تقسيم النص العربي بدقة حسب الارتفاع الفعلي للسطور المقاسة بواسطة TextPainter
  List<String> _paginateTextWithPainter({
    required String fullText,
    required TextStyle style,
    required double maxWidth,
    required double maxHeightFirstPage,
    required double maxHeightOtherPages,
  }) {
    final List<String> pages = [];
    final List<String> paragraphs = fullText.split('\n');
    final StringBuffer currentBuffer = StringBuffer();
    int pageIndex = 0;

    for (final para in paragraphs) {
      final words = para.split(' ');
      for (int i = 0; i < words.length; i++) {
        final word = words[i];
        final separator = currentBuffer.isEmpty ? '' : (i == 0 ? '\n' : ' ');
        final candidate = '${currentBuffer.toString()}$separator$word';

        final painter = TextPainter(
          text: TextSpan(text: candidate, style: style),
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
        )..layout(maxWidth: maxWidth);

        final limit = pageIndex == 0 ? maxHeightFirstPage : maxHeightOtherPages;

        if (painter.height <= limit) {
          currentBuffer.write('$separator$word');
        } else {
          if (currentBuffer.isNotEmpty) {
            pages.add(currentBuffer.toString().trim());
            currentBuffer.clear();
            pageIndex++;
          }
          currentBuffer.write(word);
        }
      }
      if (currentBuffer.isNotEmpty) {
        currentBuffer.write('\n');
      }
    }

    if (currentBuffer.toString().trim().isNotEmpty) {
      pages.add(currentBuffer.toString().trim());
    }

    return pages.isEmpty ? [fullText] : pages;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _docTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'عنوان المستند (يظهر في أعلى الصفحة الأولى)',
                    prefixIcon: Icon(Icons.title_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'محتوى النص العربي:',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                      ),
                    ),
                    QuickInputActionBar(controller: _bodyCtrl, palette: p),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bodyCtrl,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    hintText: 'اكتب أو الصق هنا أي مقال أو بحث أو ملخص عربي طويل وسيتم تنسيقه وتقسيمه تلقائياً إلى صفحات A4 بحروف متصلة واضحة...',
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'حجم الخط: ${_fontSize.round()}',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Slider(
                            value: _fontSize,
                            min: 24,
                            max: 54,
                            activeColor: p.accentSecondary,
                            onChanged: (v) => setState(() => _fontSize = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تباعد الأسطر: ${_lineHeight.toStringAsFixed(1)}',
                            style: GoogleFonts.cairo(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          Slider(
                            value: _lineHeight,
                            min: 1.2,
                            max: 2.3,
                            activeColor: p.accentPrimary,
                            onChanged: (v) => setState(() => _lineHeight = v),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'إضافة ترقيم تلقائي للصفحات',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: p.textPrimary,
                    ),
                  ),
                  value: _addPageNumbers,
                  activeThumbColor: p.accentSecondary,
                  onChanged: (v) => setState(() => _addPageNumbers = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'إضافة الملف الناتج تلقائياً إلى مكتبتي',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: p.textPrimary,
                    ),
                  ),
                  value: _addToLibraryAutomatically,
                  activeThumbColor: p.accentSecondary,
                  onChanged: (v) =>
                      setState(() => _addToLibraryAutomatically = v),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isGenerating ? null : _generateArabicPdf,
                    icon: _isGenerating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.picture_as_pdf_rounded),
                    label: Text(
                      _isGenerating
                          ? 'جاري رسم الصفحات وتوليد الـ PDF...'
                          : 'تحويل النص إلى PDF متعدد الصفحات',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. أداة دمج الصور المتعددة إلى PDF A4 مع التحكم بالهوامش والترتيب
// ============================================================================

class _ImagesToPdfTool extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const _ImagesToPdfTool({required this.storage, required this.palette});

  @override
  State<_ImagesToPdfTool> createState() => _ImagesToPdfToolState();
}

class _ImagesToPdfToolState extends State<_ImagesToPdfTool> {
  final List<File> _selectedImages = [];
  final TextEditingController _pdfNameCtrl = TextEditingController(
    text: 'مستند_صور_مدمج',
  );
  double _pageMargin = 20.0;
  bool _isBuilding = false;

  @override
  void dispose() {
    _pdfNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    if (result.isNotEmpty) {
      setState(() {
        for (final file in result) {
          final path = file.path;
          if (path != null) {
            _selectedImages.add(File(path));
          }
        }
      });
    }
  }

  void _moveImage(int oldIndex, int newIndex) {
    if (newIndex < 0 || newIndex >= _selectedImages.length) return;
    setState(() {
      final item = _selectedImages.removeAt(oldIndex);
      _selectedImages.insert(newIndex, item);
    });
  }

  Future<void> _mergeImagesToPdf() async {
    if (_selectedImages.isEmpty) {
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'يرجى اختيار صورة واحدة على الأقل أولاً',
        isError: true,
      );
      return;
    }

    setState(() => _isBuilding = true);

    try {
      final pdf = pw.Document();

      for (final imgFile in _selectedImages) {
        final bytes = await imgFile.readAsBytes();
        final image = pw.MemoryImage(bytes);

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.all(_pageMargin),
            build: (pw.Context context) {
              return pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain));
            },
          ),
        );
      }

      final dir = await getApplicationDocumentsDirectory();
      final title = _pdfNameCtrl.text.trim().isEmpty
          ? 'صور_مدمجة'
          : _pdfNameCtrl.text.trim();
      final safeName = title.replaceAll(RegExp(r'[^\w\u0600-\u06FF]+'), '_');
      final outPath =
          '${dir.path}/${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final outFile = File(outPath);
      await outFile.writeAsBytes(await pdf.save());

      await widget.storage.addBook(
        title: title,
        filePath: outPath,
        totalPages: _selectedImages.length,
        author: 'دمج الصور',
      );

      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'تم دمج ${_selectedImages.length} صورة في ملف PDF A4 وإضافته للمكتبة!',
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'فشل دمج الصور: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isBuilding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        children: [
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _pdfNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم ملف الـ PDF الناتج',
                    prefixIcon: Icon(Icons.drive_file_rename_outline_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'حجم الهوامش حول كل صورة: ${_pageMargin.round()} نقطة',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Slider(
                  value: _pageMargin,
                  min: 0,
                  max: 72,
                  divisions: 12,
                  activeColor: p.accentSecondary,
                  onChanged: (v) => setState(() => _pageMargin = v),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickImages,
                        icon: const Icon(Icons.add_photo_alternate_rounded),
                        label: const Text('إضافة صور من الجهاز'),
                      ),
                    ),
                    if (_selectedImages.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'مسح القائمة',
                        onPressed: () =>
                            setState(() => _selectedImages.clear()),
                        icon: Icon(Icons.delete_sweep_rounded, color: p.danger),
                      ),
                    ],
                  ],
                ),
                if (_selectedImages.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'ترتيب الصفحات (${_selectedImages.length} صورة):',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.accentSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _selectedImages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final file = _selectedImages[idx];
                      return Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: p.isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.glassBorder),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                file,
                                width: 48,
                                height: 48,
                                fit: BoxFit.cover,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'صفحة ${idx + 1}: ${file.uri.pathSegments.last}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              iconSize: 20,
                              onPressed: idx > 0
                                  ? () => _moveImage(idx, idx - 1)
                                  : null,
                              icon: const Icon(Icons.arrow_upward_rounded),
                            ),
                            IconButton(
                              iconSize: 20,
                              onPressed: idx < _selectedImages.length - 1
                                  ? () => _moveImage(idx, idx + 1)
                                  : null,
                              icon: const Icon(Icons.arrow_downward_rounded),
                            ),
                            IconButton(
                              iconSize: 20,
                              onPressed: () =>
                                  setState(() => _selectedImages.removeAt(idx)),
                              icon: Icon(Icons.close_rounded, color: p.danger),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isBuilding ? null : _mergeImagesToPdf,
                    icon: const Icon(Icons.merge_type_rounded),
                    label: Text(
                      _isBuilding
                          ? 'جاري دمج الصور...'
                          : 'دمج الصور في ملف PDF A4',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. حاسبة خطة القراءة والختم اليومية
// ============================================================================

class _ReadingPlanCalculatorTool extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const _ReadingPlanCalculatorTool({
    required this.storage,
    required this.palette,
  });

  @override
  State<_ReadingPlanCalculatorTool> createState() =>
      _ReadingPlanCalculatorToolState();
}

class _ReadingPlanCalculatorToolState
    extends State<_ReadingPlanCalculatorTool> {
  final TextEditingController _totalPagesCtrl = TextEditingController(
    text: '300',
  );
  final TextEditingController _currentPageCtrl = TextEditingController(
    text: '1',
  );
  final TextEditingController _targetDaysCtrl = TextEditingController(
    text: '15',
  );
  double _minutesPerPage = 2.0;

  @override
  void dispose() {
    _totalPagesCtrl.dispose();
    _currentPageCtrl.dispose();
    _targetDaysCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final total = int.tryParse(_totalPagesCtrl.text.trim()) ?? 0;
    final current = int.tryParse(_currentPageCtrl.text.trim()) ?? 0;
    final days = (int.tryParse(_targetDaysCtrl.text.trim()) ?? 1).clamp(
      1,
      3650,
    );

    final remainingPages = (total - current).clamp(0, 100000);
    final pagesPerDay = (remainingPages / days).ceil();
    final dailyMinutesNeeded = (pagesPerDay * _minutesPerPage).round();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        children: [
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.storage.books.isNotEmpty) ...[
                  Text(
                    'استيراد بيانات كتاب من مكتبتك:',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.accentSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.storage.books.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final b = widget.storage.books[idx];
                        return ActionChip(
                          label: Text(
                            b.title,
                            style: GoogleFonts.cairo(fontSize: 11),
                          ),
                          onPressed: () {
                            setState(() {
                              _totalPagesCtrl.text = '${b.totalPages}';
                              _currentPageCtrl.text = '${b.currentPage}';
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _totalPagesCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'إجمالي الصفحات',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _currentPageCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'الصفحة الحالية',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _targetDaysCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'عدد الأيام المستهدفة لختم الكتاب',
                    prefixIcon: Icon(Icons.event_available_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'متوسط سرعة القراءة: ${_minutesPerPage.toStringAsFixed(1)} دقيقة لكل صفحة',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Slider(
                  value: _minutesPerPage,
                  min: 0.5,
                  max: 6.0,
                  divisions: 11,
                  activeColor: p.accentSecondary,
                  onChanged: (v) => setState(() => _minutesPerPage = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // بطاقة النتائج التفاعلية
          GlassContainer(
            palette: p,
            customBorderColor: p.accentSecondary.withValues(alpha: 0.6),
            child: Column(
              children: [
                Text(
                  'خطة الختم المقترحة لك',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.accentSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _PlanMetricBox(
                      label: 'الصفحات المتبقية',
                      value: '$remainingPages',
                      unit: 'صفحة',
                      palette: p,
                    ),
                    _PlanMetricBox(
                      label: 'الورد اليومي',
                      value: '$pagesPerDay',
                      unit: 'صفحة / يوم',
                      palette: p,
                    ),
                    _PlanMetricBox(
                      label: 'الوقت اليومي',
                      value: '$dailyMinutesNeeded',
                      unit: 'دقيقة / يوم',
                      palette: p,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: dailyMinutesNeeded > 0
                        ? () async {
                            await widget.storage.updateDailyGoal(
                              dailyMinutesNeeded,
                            );
                            if (!context.mounted) return;
                            StudioClipboardHelper.showStudioSnackBar(
                              context,
                              'تم تحديث هدفك اليومي في لوحة التحكم إلى $dailyMinutesNeeded دقيقة!',
                              isSuccess: true,
                            );
                          }
                        : null,
                    icon: const Icon(Icons.track_changes_rounded),
                    label: const Text('اعتماد الوقت كهدف يومي في التطبيق'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanMetricBox extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final StudioPalette palette;

  const _PlanMetricBox({
    required this.label,
    required this.value,
    required this.unit,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: GoogleFonts.cairo(fontSize: 11, color: palette.textMuted),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.cairo(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: palette.textPrimary,
          ),
        ),
        Text(
          unit,
          style: GoogleFonts.cairo(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: palette.accentSecondary,
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// 4. مولد بطاقات الاقتباس المصورة (حفظ الاقتباس كصورة PNG أنيقة)
// ============================================================================

class _QuoteCardGeneratorTool extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const _QuoteCardGeneratorTool({required this.storage, required this.palette});

  @override
  State<_QuoteCardGeneratorTool> createState() =>
      _QuoteCardGeneratorToolState();
}

class _QuoteCardGeneratorToolState extends State<_QuoteCardGeneratorTool> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  final TextEditingController _quoteCtrl = TextEditingController(
    text: 'القراءة تمنحنا حياةً أخرى نعيشها بكل تفاصيلها دون أن نغادر مكاننا.',
  );
  final TextEditingController _sourceCtrl = TextEditingController(
    text: 'مقتطفات معرفية',
  );
  int _gradientIndex = 0;
  bool _isExporting = false;

  final List<List<Color>> _cardGradients = const [
    [Color(0xFF0F172A), Color(0xFF311068), Color(0xFF1E1B4B)],
    [Color(0xFF064E3B), Color(0xFF0F766E), Color(0xFF022C22)],
    [Color(0xFF4C0519), Color(0xFF881337), Color(0xFF1F2937)],
    [Color(0xFF1E3A8A), Color(0xFF0369A1), Color(0xFF0F172A)],
    [Color(0xFF27272A), Color(0xFF18181B), Color(0xFF09090B)],
  ];

  @override
  void dispose() {
    _quoteCtrl.dispose();
    _sourceCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportQuoteCardAsPng() async {
    setState(() => _isExporting = true);
    try {
      final boundary =
          _cardBoundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (byteData != null) {
        final dir = await getApplicationDocumentsDirectory();
        final filePath =
            '${dir.path}/quote_card_${DateTime.now().millisecondsSinceEpoch}.png';
        final file = File(filePath);
        await file.writeAsBytes(byteData.buffer.asUint8List());

        if (!mounted) return;
        StudioClipboardHelper.showStudioSnackBar(
          context,
          'تم حفظ بطاقة الاقتباس كصورة PNG عالية الدقة في:\n$filePath',
          isSuccess: true,
        );
      }
    } catch (e) {
      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'تعذر تصدير البطاقة: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final colors = _cardGradients[_gradientIndex % _cardGradients.length];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        children: [
          // معاينة البطاقة القابلة للالتقاط كصورة PNG
          RepaintBoundary(
            key: _cardBoundaryKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: colors,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: colors.first.withValues(alpha: 0.45),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.format_quote_rounded,
                    color: Colors.white.withValues(alpha: 0.55),
                    size: 38,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _quoteCtrl.text.trim().isEmpty
                        ? 'اكتب اقتباسك الملهم هنا...'
                        : _quoteCtrl.text.trim(),
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.65,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    height: 1.5,
                    width: 60,
                    color: const Color(0xFF38BDF8),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _sourceCtrl.text.trim(),
                          style: GoogleFonts.cairo(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                      Text(
                        'Pro PDF Studio',
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // اختيار خلفية البطاقة
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_cardGradients.length, (index) {
              final isSelected = _gradientIndex == index;
              return GestureDetector(
                onTap: () => setState(() => _gradientIndex = index),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: _cardGradients[index]),
                    shape: BoxShape.circle,
                    border: isSelected
                        ? Border.all(color: p.accentSecondary, width: 3)
                        : Border.all(color: p.glassBorder),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.storage.quotes.isNotEmpty) ...[
                  Text(
                    'اختر من اقتباساتك المحفوظة:',
                    style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.accentSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.storage.quotes.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final q = widget.storage.quotes[idx];
                        return ActionChip(
                          label: Text(
                            q.quoteText.length > 26
                                ? '${q.quoteText.substring(0, 26)}...'
                                : q.quoteText,
                            style: GoogleFonts.cairo(fontSize: 11),
                          ),
                          onPressed: () {
                            setState(() {
                              _quoteCtrl.text = q.quoteText;
                              _sourceCtrl.text =
                                  '${q.bookTitle} - صفحة ${q.pageNumber}';
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'نص الاقتباس:',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                    QuickInputActionBar(controller: _quoteCtrl, palette: p),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _quoteCtrl,
                  maxLines: 3,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'اكتب نص الاقتباس...',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sourceCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'اسم الكتاب أو المؤلف',
                    prefixIcon: Icon(Icons.menu_book_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isExporting ? null : _exportQuoteCardAsPng,
                    icon: const Icon(Icons.image_rounded),
                    label: Text(
                      _isExporting
                          ? 'جاري حفظ الصورة...'
                          : 'حفظ البطاقة كصورة PNG عالية الدقة',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 5. نظام النسخ الاحتياطي الشامل (تصدير واستيراد JSON و TXT)
// ============================================================================

class _BackupAndRestoreTool extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const _BackupAndRestoreTool({required this.storage, required this.palette});

  @override
  State<_BackupAndRestoreTool> createState() => _BackupAndRestoreToolState();
}

class _BackupAndRestoreToolState extends State<_BackupAndRestoreTool> {
  Future<void> _exportJsonFile() async {
    try {
      final jsonStr = widget.storage.exportFullBackupJson();
      final dir = await getApplicationDocumentsDirectory();
      final filePath =
          '${dir.path}/ProPdfStudio_Backup_${DateTime.now().millisecondsSinceEpoch}.json';
      await File(filePath).writeAsString(jsonStr);

      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'تم تصدير النسخة الاحتياطية الكاملة (JSON) إلى:\n$filePath',
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'خطأ أثناء التصدير: $e',
        isError: true,
      );
    }
  }

  Future<void> _exportTxtKnowledgeFile() async {
    try {
      final txtStr = widget.storage.exportKnowledgeAsReadableText();
      final dir = await getApplicationDocumentsDirectory();
      final filePath =
          '${dir.path}/ProPdfStudio_Notes_${DateTime.now().millisecondsSinceEpoch}.txt';
      await File(filePath).writeAsString(txtStr);

      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'تم تصدير أرشيف الملاحظات والاقتباسات (TXT) إلى:\n$filePath',
        isSuccess: true,
      );
    } catch (e) {
      if (!mounted) return;
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'خطأ أثناء تصدير النص: $e',
        isError: true,
      );
    }
  }

  Future<void> _importJsonFromFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result.isEmpty || result.single.path == null) return;

    final file = File(result.single.path!);
    final content = await file.readAsString();
    final success = await widget.storage.importFullBackupJson(content);

    if (!mounted) return;
    if (success) {
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'تمت استعادة جميع البيانات والملاحظات بنجاح!',
        isSuccess: true,
      );
    } else {
      StudioClipboardHelper.showStudioSnackBar(
        context,
        'ملف النسخة الاحتياطية غير صالح أو تالف.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        children: [
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تصدير البيانات والأرشيف المعرفي',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'احفظ نسخة كاملة من كتبك، مجلداتك، ملاحظاتك، اقتباساتك، وإحصائياتك اليومية.',
                  style: GoogleFonts.cairo(fontSize: 12, color: p.textMuted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _exportJsonFile,
                    icon: const Icon(Icons.data_object_rounded),
                    label: const Text('تصدير نسخة احتياطية كاملة (JSON)'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _exportTxtKnowledgeFile,
                    icon: const Icon(Icons.text_snippet_rounded),
                    label: const Text(
                      'تصدير الملاحظات والاقتباسات كملف نصي (TXT)',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => StudioClipboardHelper.copyText(
                      context,
                      widget.storage.exportFullBackupJson(),
                      successMessage: 'تم نسخ كود JSON الاحتياطي للحافظة',
                    ),
                    icon: const Icon(Icons.copy_all_rounded),
                    label: const Text('نسخ بيانات JSON مباشرة إلى الحافظة'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'استعادة نسخة احتياطية سابقة',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'استورد ملف JSON تم تصديره مسبقاً لاسترجاع مكتبتك وملاحظاتك بالكامل.',
                  style: GoogleFonts.cairo(fontSize: 12, color: p.textMuted),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: p.accentSecondary,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: _importJsonFromFile,
                    icon: const Icon(Icons.upload_file_rounded),
                    label: const Text('اختيار ملف JSON واستعادة البيانات'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storageEngine = KnowledgeStorageEngine();
  await storageEngine.init();
  runApp(ProPdfKnowledgeStudioApp(storage: storageEngine));
}

class ProPdfKnowledgeStudioApp extends StatelessWidget {
  final KnowledgeStorageEngine storage;

  const ProPdfKnowledgeStudioApp({super.key, required this.storage});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: storage,
      builder: (context, _) {
        final palette = StudioPalette.fromMode(storage.settings.themeMode);

        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: palette.isDark
                ? Brightness.light
                : Brightness.dark,
          ),
        );

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Pro PDF & Knowledge Studio',
          theme: palette.toThemeData(),
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: MainStudioShell(storage: storage),
        );
      },
    );
  }
}

/// الهيكل الرئيسي للتطبيق مع شريط التنقل السفلي الزجاجي
class MainStudioShell extends StatefulWidget {
  final KnowledgeStorageEngine storage;

  const MainStudioShell({super.key, required this.storage});

  @override
  State<MainStudioShell> createState() => _MainStudioShellState();
}

class _MainStudioShellState extends State<MainStudioShell> {
  int _currentIndex = 0;

  Future<void> _importNewPdfBook({String? preselectedFolderId}) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result.isEmpty || result.single.path == null) return;
    final path = result.single.path!;
    final rawName = result.single.name;
    final cleanTitle = rawName.toLowerCase().endsWith('.pdf')
        ? rawName.substring(0, rawName.length - 4)
        : rawName;

    final book = await widget.storage.addBook(
      title: cleanTitle,
      filePath: path,
      folderId: preselectedFolderId,
    );

    if (!mounted) return;
    StudioClipboardHelper.showStudioSnackBar(
      context,
      'تمت إضافة "${book.title}" إلى مكتبتك!',
      isSuccess: true,
    );

    _openPdfReader(book);
  }

  void _openPdfReader(PdfBook book, {int? initialPage}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfReaderScreen(
          book: book,
          storage: widget.storage,
          initialPageOverride: initialPage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.storage,
      builder: (context, _) {
        final palette = StudioPalette.fromMode(
          widget.storage.settings.themeMode,
        );

        final pages = [
          _DashboardTab(
            storage: widget.storage,
            palette: palette,
            onOpenBook: _openPdfReader,
            onImportBook: () => _importNewPdfBook(),
            onNavigateToTab: (idx) => setState(() => _currentIndex = idx),
          ),
          _LibraryAndFoldersTab(
            storage: widget.storage,
            palette: palette,
            onOpenBook: _openPdfReader,
            onImportBook: _importNewPdfBook,
          ),
          _KnowledgeAndFlashcardsTab(
            storage: widget.storage,
            palette: palette,
            onOpenBookAtPage: _openPdfReader,
          ),
          ToolsAndConvertersScreen(storage: widget.storage, palette: palette),
          _SettingsAndThemesTab(storage: widget.storage, palette: palette),
        ];

        return GlowingStudioBackground(
          palette: palette,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              bottom: false,
              child: IndexedStack(index: _currentIndex, children: pages),
            ),
            floatingActionButton: _currentIndex == 0 || _currentIndex == 1
                ? FloatingActionButton.extended(
                    backgroundColor: palette.accentPrimary,
                    foregroundColor: Colors.white,
                    onPressed: () => _importNewPdfBook(),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(
                      'استيراد PDF',
                      style: GoogleFonts.cairo(fontWeight: FontWeight.w800),
                    ),
                  )
                : null,
            bottomNavigationBar: _buildGlassBottomNav(palette),
          ),
        );
      },
    );
  }

  Widget _buildGlassBottomNav(StudioPalette palette) {
    final items = [
      (Icons.dashboard_rounded, 'الرئيسية'),
      (Icons.local_library_rounded, 'المكتبة'),
      (Icons.psychology_rounded, 'المعرفة'),
      (Icons.handyman_rounded, 'الأدوات'),
      (Icons.tune_rounded, 'الإعدادات'),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: GlassContainer(
          palette: palette,
          borderRadius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (idx) {
              final isSelected = _currentIndex == idx;
              final item = items[idx];
              return InkWell(
                onTap: () => setState(() => _currentIndex = idx),
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? palette.accentPrimary.withValues(alpha: 0.24)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: isSelected
                        ? Border.all(
                            color: palette.accentSecondary.withValues(
                              alpha: 0.5,
                            ),
                          )
                        : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        item.$1,
                        size: 22,
                        color: isSelected
                            ? palette.accentSecondary
                            : palette.textMuted,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.$2,
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: isSelected
                              ? palette.textPrimary
                              : palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 1. الشاشة الرئيسية ولوحة التحكم (Dashboard) بالرسوم البيانية
// ============================================================================

class _DashboardTab extends StatelessWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;
  final void Function(PdfBook book, {int? initialPage}) onOpenBook;
  final VoidCallback onImportBook;
  final void Function(int index) onNavigateToTab;

  const _DashboardTab({
    required this.storage,
    required this.palette,
    required this.onOpenBook,
    required this.onImportBook,
    required this.onNavigateToTab,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final recentBooks = List<PdfBook>.from(storage.books)
      ..sort((a, b) => b.lastOpenedAt.compareTo(a.lastOpenedAt));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // الترويسة الترحيبية وزر تبديل الثيم السريع
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pro PDF & Knowledge Studio',
                      style: GoogleFonts.cairo(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'مساحتك الذكية للقراءة العميقة وبناء المعرفة',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'تبديل الثيم السريع',
                onPressed: () {
                  final nextIdx =
                      (storage.settings.themeMode.index + 1) %
                      AppThemeMode.values.length;
                  storage.updateThemeMode(AppThemeMode.values[nextIdx]);
                },
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: p.accentPrimary.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                    border: Border.all(color: p.glassBorder),
                  ),
                  child: Icon(
                    p.mode == AppThemeMode.lightSoft
                        ? Icons.dark_mode_rounded
                        : p.mode == AppThemeMode.darkGlowing
                        ? Icons.contrast_rounded
                        : Icons.wb_sunny_rounded,
                    color: p.accentSecondary,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // بطاقة الهدف اليومي مع الحلقة الدائرية والسلسلة المتتالية
          GlassContainer(
            palette: p,
            customBorderColor: p.accentPrimary.withValues(alpha: 0.45),
            child: Row(
              children: [
                DailyGoalRingWidget(
                  progress: storage.todayGoalProgress,
                  minutesRead: storage.todayMinutesRead,
                  goalMinutes: storage.settings.dailyGoalMinutes,
                  palette: p,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: p.warning.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.local_fire_department_rounded,
                              color: p.warning,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'سلسلة الالتزام: ${storage.currentStreakDays} يوم',
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: p.warning,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        storage.todayGoalProgress >= 1.0
                            ? 'أنجزت هدفك اليومي بالكامل! استمر في التميز.'
                            : 'تبقى ${math.max(0, storage.settings.dailyGoalMinutes - storage.todayMinutesRead)} دقيقة لإتمام وردك اليومي.',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'إجمالي القراءة الكلي: ${storage.totalMinutesAllTime} دقيقة',
                        style: GoogleFonts.cairo(
                          fontSize: 11,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // بطاقات الإحصائيات السريعة الأربع
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 2.15,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              _StatSummaryCard(
                title: 'الكتب والمستندات',
                value: '${storage.books.length}',
                icon: Icons.menu_book_rounded,
                accentColor: p.accentSecondary,
                palette: p,
                onTap: () => onNavigateToTab(1),
              ),
              _StatSummaryCard(
                title: 'الملاحظات المعرفية',
                value: '${storage.notes.length}',
                icon: Icons.sticky_note_2_rounded,
                accentColor: const Color(0xFFFFD54F),
                palette: p,
                onTap: () => onNavigateToTab(2),
              ),
              _StatSummaryCard(
                title: 'الاقتباسات المحفوظة',
                value: '${storage.quotes.length}',
                icon: Icons.format_quote_rounded,
                accentColor: const Color(0xFF69F0AE),
                palette: p,
                onTap: () => onNavigateToTab(2),
              ),
              _StatSummaryCard(
                title: 'جلسات التركيز',
                value: '${storage.sessions.length}',
                icon: Icons.timer_rounded,
                accentColor: p.accentPrimary,
                palette: p,
                onTap: () => onNavigateToTab(3),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // المخطط البياني الأسبوعي لدقائق القراءة
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'نشاط القراءة خلال آخر 7 أيام',
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      'الهدف: ${storage.settings.dailyGoalMinutes} د',
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: p.accentSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                WeeklyReadingChart(
                  stats: storage.getLast7DaysStats(),
                  dailyGoalMinutes: storage.settings.dailyGoalMinutes,
                  palette: p,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // قسم متابعة القراءة السريعة
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'متابعة القراءة مؤخراً',
                style: GoogleFonts.cairo(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              if (recentBooks.isNotEmpty)
                TextButton(
                  onPressed: () => onNavigateToTab(1),
                  child: const Text('عرض الكل'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (recentBooks.isEmpty)
            GlassContainer(
              palette: p,
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.upload_file_rounded,
                      size: 42,
                      color: p.accentSecondary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'مكتبتك جاهزة! ابدأ باستيراد أول ملف PDF الآن',
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: onImportBook,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('اختيار ملف PDF'),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: math.min(4, recentBooks.length),
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, idx) {
                final book = recentBooks[idx];
                return _BookListTileCard(
                  book: book,
                  storage: storage,
                  palette: p,
                  onTap: () => onOpenBook(book),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _StatSummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color accentColor;
  final StudioPalette palette;
  final VoidCallback onTap;

  const _StatSummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: GoogleFonts.cairo(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 11,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. نظام المجلدات وتنظيم المكتبة (Library & Folders)
// ============================================================================

class _LibraryAndFoldersTab extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;
  final void Function(PdfBook book, {int? initialPage}) onOpenBook;
  final Future<void> Function({String? preselectedFolderId}) onImportBook;

  const _LibraryAndFoldersTab({
    required this.storage,
    required this.palette,
    required this.onOpenBook,
    required this.onImportBook,
  });

  @override
  State<_LibraryAndFoldersTab> createState() => _LibraryAndFoldersTabState();
}

class _LibraryAndFoldersTabState extends State<_LibraryAndFoldersTab> {
  String _selectedFolderFilter = 'ALL'; // ALL, FAVORITES, أو معرف مجلد
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _showCreateFolderDialog() {
    final nameCtrl = TextEditingController();
    int selectedColor = 0xFF7C4DFF;
    String selectedIcon = 'folder';

    final colors = [0xFF7C4DFF, 0xFF00E5FF, 0xFF10B981, 0xFFF59E0B, 0xFFEC4899];
    final icons = [
      'folder',
      'school',
      'menu_book',
      'work',
      'science',
      'code',
      'star',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('إنشاء مجلد جديد'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'اسم المجلد أو التصنيف',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('لون المجلد:', style: GoogleFonts.cairo(fontSize: 12)),
                  const SizedBox(height: 6),
                  Row(
                    children: colors.map((c) {
                      return GestureDetector(
                        onTap: () => setDialogState(() => selectedColor = c),
                        child: Container(
                          margin: const EdgeInsets.only(left: 8),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: selectedColor == c
                                ? Border.all(color: Colors.white, width: 2.5)
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'أيقونة المجلد:',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: icons.map((ic) {
                      final isSel = selectedIcon == ic;
                      return InkWell(
                        onTap: () => setDialogState(() => selectedIcon = ic),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSel
                                ? Color(selectedColor).withValues(alpha: 0.25)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSel
                                  ? Color(selectedColor)
                                  : widget.palette.glassBorder,
                            ),
                          ),
                          child: Icon(resolveFolderIcon(ic), size: 20),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (nameCtrl.text.trim().isEmpty) return;
                    await widget.storage.addFolder(
                      nameCtrl.text.trim(),
                      colorValue: selectedColor,
                      iconName: selectedIcon,
                    );
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                  },
                  child: const Text('إنشاء'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showBookOptionsSheet(PdfBook book) {
    final p = widget.palette;
    final titleCtrl = TextEditingController(text: book.title);
    final authorCtrl = TextEditingController(text: book.author);
    String? chosenFolderId = book.folderId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'إدارة وتنظيم الكتاب',
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'عنوان الكتاب',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: authorCtrl,
                    decoration: const InputDecoration(labelText: 'اسم المؤلف'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    initialValue: chosenFolderId,
                    decoration: const InputDecoration(labelText: 'المجلد'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('بدون مجلد (عام)'),
                      ),
                      ...widget.storage.folders.map(
                        (f) => DropdownMenuItem<String?>(
                          value: f.id,
                          child: Text(f.name),
                        ),
                      ),
                    ],
                    onChanged: (val) =>
                        setModalState(() => chosenFolderId = val),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await widget.storage.updateBook(
                              book.copyWith(
                                title: titleCtrl.text.trim().isEmpty
                                    ? book.title
                                    : titleCtrl.text.trim(),
                                author: authorCtrl.text.trim(),
                                folderId: chosenFolderId,
                                clearFolder: chosenFolderId == null,
                              ),
                            );
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            StudioClipboardHelper.showStudioSnackBar(
                              context,
                              'تم حفظ تعديلات الكتاب',
                              isSuccess: true,
                            );
                          },
                          icon: const Icon(Icons.save_rounded),
                          label: const Text('حفظ التعديلات'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      IconButton(
                        tooltip: 'حذف الكتاب من المكتبة',
                        onPressed: () async {
                          await widget.storage.deleteBook(book.id);
                          if (!ctx.mounted) return;
                          Navigator.pop(ctx);
                          StudioClipboardHelper.showStudioSnackBar(
                            context,
                            'تمت إزالة الكتاب من المكتبة',
                          );
                        },
                        icon: Icon(
                          Icons.delete_forever_rounded,
                          color: p.danger,
                          size: 28,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    final filteredBooks = widget.storage.books.where((b) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          b.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          b.author.toLowerCase().contains(_searchQuery.toLowerCase());

      if (!matchesSearch) return false;
      if (_selectedFolderFilter == 'ALL') return true;
      if (_selectedFolderFilter == 'FAVORITES') return b.isFavorite;
      return b.folderId == _selectedFolderFilter;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'المكتبة والمجلدات (${widget.storage.books.length})',
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _showCreateFolderDialog,
                icon: const Icon(Icons.create_new_folder_rounded, size: 18),
                label: const Text('مجلد جديد'),
              ),
            ],
          ),
        ),
        // شريط البحث
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
            decoration: InputDecoration(
              hintText: 'ابحث بعنوان الكتاب أو المؤلف...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 10),
        // شريط المجلدات والتصنيفات
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _FolderChip(
                label: 'الكل (${widget.storage.books.length})',
                icon: Icons.all_inclusive_rounded,
                color: p.accentSecondary,
                isSelected: _selectedFolderFilter == 'ALL',
                palette: p,
                onTap: () => setState(() => _selectedFolderFilter = 'ALL'),
              ),
              const SizedBox(width: 8),
              _FolderChip(
                label: 'المفضلة',
                icon: Icons.favorite_rounded,
                color: p.danger,
                isSelected: _selectedFolderFilter == 'FAVORITES',
                palette: p,
                onTap: () =>
                    setState(() => _selectedFolderFilter = 'FAVORITES'),
              ),
              ...widget.storage.folders.map((folder) {
                final count = widget.storage.books
                    .where((b) => b.folderId == folder.id)
                    .length;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FolderChip(
                    label: '${folder.name} ($count)',
                    icon: resolveFolderIcon(folder.iconName),
                    color: Color(folder.colorValue),
                    isSelected: _selectedFolderFilter == folder.id,
                    palette: p,
                    onTap: () =>
                        setState(() => _selectedFolderFilter = folder.id),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filteredBooks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.folder_open_rounded,
                        size: 48,
                        color: p.textMuted,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'لا توجد كتب مطابقة في هذا القسم',
                        style: GoogleFonts.cairo(color: p.textMuted),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 95),
                  itemCount: filteredBooks.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final book = filteredBooks[idx];
                    return _BookListTileCard(
                      book: book,
                      storage: widget.storage,
                      palette: p,
                      onTap: () => widget.onOpenBook(book),
                      onMoreTap: () => _showBookOptionsSheet(book),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FolderChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final StudioPalette palette;
  final VoidCallback onTap;

  const _FolderChip({
    required this.label,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.25)
              : (palette.isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color : palette.glassBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookListTileCard extends StatelessWidget {
  final PdfBook book;
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;

  const _BookListTileCard({
    required this.book,
    required this.storage,
    required this.palette,
    required this.onTap,
    this.onMoreTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final notesCount = storage.getNotesForBook(book.id).length;
    final fileExists = File(book.filePath).existsSync();

    return GlassContainer(
      palette: p,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 50,
            height: 64,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [p.accentPrimary, p.accentGlow],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.picture_as_pdf_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                Text(
                  '${book.progressPercentage}%',
                  style: GoogleFonts.cairo(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    if (!fileExists)
                      Tooltip(
                        message: 'الملف غير موجود على الجهاز',
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: p.warning,
                          size: 18,
                        ),
                      ),
                  ],
                ),
                Text(
                  'صفحة ${book.currentPage} من ${book.totalPages} • $notesCount ملاحظة',
                  style: GoogleFonts.cairo(fontSize: 11, color: p.textMuted),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: book.progress,
                    minHeight: 5,
                    backgroundColor: p.isDark
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.black.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      p.accentSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => storage.toggleBookFavorite(book.id),
                icon: Icon(
                  book.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: book.isFavorite ? p.danger : p.textMuted,
                  size: 20,
                ),
              ),
              if (onMoreTap != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: onMoreTap,
                  icon: Icon(
                    Icons.more_vert_rounded,
                    color: p.textMuted,
                    size: 20,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. نظام الملاحظات المتقدم + وضع الاختبار التفاعلي (Flashcards & Quiz Mode)
// ============================================================================

class _KnowledgeAndFlashcardsTab extends StatefulWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;
  final void Function(PdfBook book, {int? initialPage}) onOpenBookAtPage;

  const _KnowledgeAndFlashcardsTab({
    required this.storage,
    required this.palette,
    required this.onOpenBookAtPage,
  });

  @override
  State<_KnowledgeAndFlashcardsTab> createState() =>
      _KnowledgeAndFlashcardsTabState();
}

class _KnowledgeAndFlashcardsTabState
    extends State<_KnowledgeAndFlashcardsTab> {
  int _subMode = 0; // 0: الملاحظات, 1: وضع الاختبار Flashcards, 2: الاقتباسات
  int _flashcardIndex = 0;
  bool _isCardFlipped = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'بنك المعرفة والمراجعة الذكية',
                  style: GoogleFonts.cairo(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        // أزرار التبديل بين الملاحظات، وضع الاختبار التفاعلي، والاقتباسات
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _SubSegmentButton(
                  title: 'الملاحظات (${widget.storage.notes.length})',
                  icon: Icons.notes_rounded,
                  isSelected: _subMode == 0,
                  palette: p,
                  onTap: () => setState(() => _subMode = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SubSegmentButton(
                  title: 'اختبار Flashcards',
                  icon: Icons.style_rounded,
                  isSelected: _subMode == 1,
                  palette: p,
                  onTap: () => setState(() {
                    _subMode = 1;
                    _flashcardIndex = 0;
                    _isCardFlipped = false;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SubSegmentButton(
                  title: 'الاقتباسات (${widget.storage.quotes.length})',
                  icon: Icons.format_quote_rounded,
                  isSelected: _subMode == 2,
                  palette: p,
                  onTap: () => setState(() => _subMode = 2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _subMode == 0
              ? _buildNotesListView(p)
              : _subMode == 1
              ? _buildFlashcardsQuizView(p)
              : _buildQuotesListView(p),
        ),
      ],
    );
  }

  Widget _buildNotesListView(StudioPalette p) {
    final notes = widget.storage.notes;
    if (notes.isEmpty) {
      return Center(
        child: Text(
          'لا توجد ملاحظات بعد. افتح أي كتاب ودون ملاحظاتك المعرفية!',
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(color: p.textMuted),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: notes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final note = notes[idx];
        return GlassContainer(
          palette: p,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: Color(note.highlightColorValue),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.title,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'نسخ الملاحظة',
                    iconSize: 18,
                    onPressed: () => StudioClipboardHelper.copyText(
                      context,
                      '${note.title}\n${note.content}',
                    ),
                    icon: Icon(Icons.copy_rounded, color: p.textMuted),
                  ),
                  IconButton(
                    tooltip: 'حذف',
                    iconSize: 18,
                    onPressed: () => widget.storage.deleteNote(note.id),
                    icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                  ),
                ],
              ),
              Text(
                '${note.bookTitle} • صفحة ${note.pageNumber}',
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: p.accentSecondary,
                ),
              ),
              if (note.content.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  note.content,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: p.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: () => widget.storage.toggleNoteMastered(note.id),
                    child: Row(
                      children: [
                        Icon(
                          note.isMastered
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: note.isMastered ? p.success : p.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          note.isMastered ? 'تم الإتقان' : 'قيد المراجعة',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: note.isMastered ? p.success : p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final matchingBooks = widget.storage.books
                          .where((b) => b.id == note.bookId)
                          .toList();
                      if (matchingBooks.isNotEmpty) {
                        widget.onOpenBookAtPage(
                          matchingBooks.first,
                          initialPage: note.pageNumber,
                        );
                      } else {
                        StudioClipboardHelper.showStudioSnackBar(
                          context,
                          'الكتاب المرتبط بهذه الملاحظة غير موجود في المكتبة حالياً',
                          isError: true,
                        );
                      }
                    },
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('فتح الصفحة بالكتاب'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// وضع الاختبار التفاعلي (Flashcards & Quiz Mode) للمراجعة النشطة
  Widget _buildFlashcardsQuizView(StudioPalette p) {
    final notes = widget.storage.notes;
    if (notes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'أضف ملاحظات أثناء قراءتك للكتب لتتحول تلقائياً إلى بطاقات اختبار ومراجعة ذكية هنا!',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(color: p.textMuted),
          ),
        ),
      );
    }

    final safeIndex = _flashcardIndex % notes.length;
    final currentNote = notes[safeIndex];
    final masteredCount = notes.where((n) => n.isMastered).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'البطاقة ${safeIndex + 1} من ${notes.length}',
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              Text(
                'المُتقن: $masteredCount / ${notes.length}',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // البطاقة التفاعلية القابلة للقلب
          GestureDetector(
            onTap: () => setState(() => _isCardFlipped = !_isCardFlipped),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 260),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: _isCardFlipped
                      ? [
                          p.accentSecondary.withValues(alpha: 0.22),
                          p.surfaceCard,
                        ]
                      : [
                          p.accentPrimary.withValues(alpha: 0.28),
                          p.surfaceCard,
                        ],
                ),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: _isCardFlipped ? p.accentSecondary : p.accentPrimary,
                  width: 1.6,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _isCardFlipped
                          ? 'الإجابة والشرح'
                          : 'السؤال / الفكرة الرئيسية',
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.accentSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _isCardFlipped
                        ? (currentNote.content.isEmpty
                              ? currentNote.title
                              : currentNote.content)
                        : (currentNote.questionPrompt != null &&
                                  currentNote.questionPrompt!.isNotEmpty
                              ? currentNote.questionPrompt!
                              : 'ما تفاصيل: ${currentNote.title}؟'),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.6,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'اضغط على البطاقة لقلبها (${currentNote.bookTitle} - ص ${currentNote.pageNumber})',
                    style: GoogleFonts.cairo(fontSize: 11, color: p.textMuted),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _flashcardIndex =
                          (_flashcardIndex - 1 + notes.length) % notes.length;
                      _isCardFlipped = false;
                    });
                  },
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('السابق'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: currentNote.isMastered
                        ? p.success
                        : p.accentPrimary,
                  ),
                  onPressed: () async {
                    await widget.storage.toggleNoteMastered(currentNote.id);
                    setState(() {
                      _flashcardIndex = (_flashcardIndex + 1) % notes.length;
                      _isCardFlipped = false;
                    });
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: Text(
                    currentNote.isMastered ? 'متقن ✓' : 'أتممت حفظها',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _flashcardIndex = (_flashcardIndex + 1) % notes.length;
                      _isCardFlipped = false;
                    });
                  },
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('التالي'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuotesListView(StudioPalette p) {
    final quotes = widget.storage.quotes;
    if (quotes.isEmpty) {
      return Center(
        child: Text(
          'لا توجد اقتباسات محفوظة بعد.',
          style: GoogleFonts.cairo(color: p.textMuted),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      itemCount: quotes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final q = quotes[idx];
        return GlassContainer(
          palette: p,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '«${q.quoteText}»',
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.6,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '— ${q.bookTitle} (صفحة ${q.pageNumber})',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.accentSecondary,
                      ),
                    ),
                  ),
                  IconButton(
                    iconSize: 18,
                    onPressed: () =>
                        StudioClipboardHelper.copyText(context, q.quoteText),
                    icon: Icon(Icons.copy_rounded, color: p.textMuted),
                  ),
                  IconButton(
                    iconSize: 18,
                    onPressed: () => widget.storage.deleteQuote(q.id),
                    icon: Icon(Icons.delete_outline_rounded, color: p.danger),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SubSegmentButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isSelected;
  final StudioPalette palette;
  final VoidCallback onTap;

  const _SubSegmentButton({
    required this.title,
    required this.icon,
    required this.isSelected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? palette.accentPrimary.withValues(alpha: 0.25)
              : (palette.isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? palette.accentSecondary : palette.glassBorder,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? palette.accentSecondary : palette.textMuted,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// 4. شاشة الإعدادات والثيمات الثلاثة وتخصيص القراءة
// ============================================================================

class _SettingsAndThemesTab extends StatelessWidget {
  final KnowledgeStorageEngine storage;
  final StudioPalette palette;

  const _SettingsAndThemesTab({required this.storage, required this.palette});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final settings = storage.settings;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الإعدادات والمظهر',
            style: GoogleFonts.cairo(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مظهر التطبيق (Themes)',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _ThemeSelectorTile(
                  title: 'الوضع الليلي المتوهج (Dark Glowing)',
                  subtitle: 'كحلي عميق وبنفسجي متوهج بتأثيرات زجاجية',
                  mode: AppThemeMode.darkGlowing,
                  currentMode: settings.themeMode,
                  previewColors: const [Color(0xFF070B1E), Color(0xFF240B36)],
                  palette: p,
                  onTap: () =>
                      storage.updateThemeMode(AppThemeMode.darkGlowing),
                ),
                const SizedBox(height: 8),
                _ThemeSelectorTile(
                  title: 'الوضع النهاري الناعم (Light Soft)',
                  subtitle: 'إضاءة نهارية مريحة للقراءة في ضوء الشمس',
                  mode: AppThemeMode.lightSoft,
                  currentMode: settings.themeMode,
                  previewColors: const [Color(0xFFF3F6FC), Color(0xFF5B21B6)],
                  palette: p,
                  onTap: () => storage.updateThemeMode(AppThemeMode.lightSoft),
                ),
                const SizedBox(height: 8),
                _ThemeSelectorTile(
                  title: 'وضع AMOLED الأسود الخالص',
                  subtitle: 'أسود نقي 100% لتوفير البطارية والقراءة الليلية',
                  mode: AppThemeMode.amoledBlack,
                  currentMode: settings.themeMode,
                  previewColors: const [Color(0xFF000000), Color(0xFFA855F7)],
                  palette: p,
                  onTap: () =>
                      storage.updateThemeMode(AppThemeMode.amoledBlack),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassContainer(
            palette: p,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'أهداف القراءة ومؤقت التركيز',
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'الهدف اليومي للقراءة: ${settings.dailyGoalMinutes} دقيقة',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.accentSecondary,
                  ),
                ),
                Slider(
                  value: settings.dailyGoalMinutes.toDouble().clamp(10, 180),
                  min: 10,
                  max: 180,
                  divisions: 17,
                  activeColor: p.accentSecondary,
                  onChanged: (v) => storage.updateDailyGoal(v.round()),
                ),
                const SizedBox(height: 8),
                Text(
                  'مدة جلسة البومودورو الواحدة: ${settings.pomodoroDurationMinutes} دقيقة',
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.accentPrimary,
                  ),
                ),
                Slider(
                  value: settings.pomodoroDurationMinutes.toDouble().clamp(
                    10,
                    90,
                  ),
                  min: 10,
                  max: 90,
                  divisions: 16,
                  activeColor: p.accentPrimary,
                  onChanged: (v) => storage.updatePomodoroDuration(v.round()),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'إظهار الشارة الذكية العائمة عند وجود ملاحظات بالصفحة',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: p.textPrimary,
                    ),
                  ),
                  value: settings.showSmartNotePill,
                  activeThumbColor: p.accentSecondary,
                  onChanged: (v) => storage.updateDefaultReaderPreferences(
                    showSmartNotePill: v,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeSelectorTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final AppThemeMode mode;
  final AppThemeMode currentMode;
  final List<Color> previewColors;
  final StudioPalette palette;
  final VoidCallback onTap;

  const _ThemeSelectorTile({
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.currentMode,
    required this.previewColors,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = mode == currentMode;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected
              ? palette.accentPrimary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? palette.accentSecondary : palette.glassBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: previewColors),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white38),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: palette.accentSecondary),
          ],
        ),
      ),
    );
  }
}
