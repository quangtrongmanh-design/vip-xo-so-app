import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;

const String kAppOpenAdUnitId = 'ca-app-pub-6728269995032831/1120924133';

class AppOpenAdManager {
  AppOpenAd? _appOpenAd;
  bool _isShowingAd = false;
  DateTime? _lastShownAt;

  void loadAd() {
    if (_appOpenAd != null) return;
    try {
      AppOpenAd.load(
        adUnitId: kAppOpenAdUnitId,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            _appOpenAd = ad;
          },
          onAdFailedToLoad: (error) {
            _appOpenAd = null;
          },
        ),
      );
    } catch (_) {
      _appOpenAd = null;
    }
  }

  void showAdIfAvailable() {
    if (_isShowingAd) return;
    if (_lastShownAt != null &&
        DateTime.now().difference(_lastShownAt!).inSeconds < 60) {
      return;
    }
    final ad = _appOpenAd;
    if (ad == null) {
      loadAd();
      return;
    }
    try {
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdShowedFullScreenContent: (ad) {
          _isShowingAd = true;
          _lastShownAt = DateTime.now();
        },
        onAdDismissedFullScreenContent: (ad) {
          _isShowingAd = false;
          try {
            ad.dispose();
          } catch (_) {}
          _appOpenAd = null;
          loadAd();
        },
        onAdFailedToShowFullScreenContent: (ad, error) {
          _isShowingAd = false;
          try {
            ad.dispose();
          } catch (_) {}
          _appOpenAd = null;
          loadAd();
        },
      );
      ad.show();
    } catch (_) {
      _isShowingAd = false;
      try {
        ad.dispose();
      } catch (_) {}
      _appOpenAd = null;
    }
  }

  void dispose() {
    try {
      _appOpenAd?.dispose();
    } catch (_) {}
    _appOpenAd = null;
  }
}

void main() {
  FlutterError.onError = (FlutterErrorDetails details) {};
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await MobileAds.instance.initialize().timeout(const Duration(seconds: 6));
    } catch (_) {}
    runApp(const MyApp());
  }, (error, stack) {});
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final AppOpenAdManager _appOpenAdManager = AppOpenAdManager();
  bool _shownInitialAd = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _appOpenAdManager.loadAd();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted || _shownInitialAd) return;
      _shownInitialAd = true;
      _appOpenAdManager.showAdIfAvailable();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appOpenAdManager.showAdIfAvailable();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appOpenAdManager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dò số',
      theme: ThemeData(
        primarySwatch: Colors.teal,
        scaffoldBackgroundColor: const Color(0xFF0F252D),
      ),
      home: const XoSoHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class XoSoHomePage extends StatefulWidget {
  const XoSoHomePage({super.key});

  @override
  State<XoSoHomePage> createState() => _XoSoHomePageState();
}

class _XoSoHomePageState extends State<XoSoHomePage> {
  bool hasSearched = false;
  bool isLoading = false;
  String? statusNote;
  String? errorMessage;
  bool showBanner = true;
  int currentIndex = 0;
  DateTime selectedDate = DateTime.now();
  late String selectedStation;

  final resultRows = [];

  final Map<int, List<String>> weeklySchedule = {
    DateTime.monday: ['TP. HCM', 'Đồng Tháp', 'Cà Mau'],
    DateTime.tuesday: ['Bến Tre', 'Vũng Tàu', 'Bạc Liêu'],
    DateTime.wednesday: ['Đồng Nai', 'Cần Thơ', 'Sóc Trăng'],
    DateTime.thursday: ['Tây Ninh', 'An Giang', 'Bình Thuận'],
    DateTime.friday: ['Vĩnh Long', 'Bình Dương', 'Trà Vinh'],
    DateTime.saturday: ['TP. HCM', 'Long An', 'Bình Phước', 'Hậu Giang'],
    DateTime.sunday: ['Tiền Giang', 'Kiên Giang', 'Đà Lạt'],
  };

  var lotteryResults = [];

  @override
  void initState() {
    super.initState();
    final todayStations = _stationsForDate(selectedDate);
    selectedStation = todayStations.first;
  }

  List<String> _stationsForDate(DateTime d) {
    return weeklySchedule[d.weekday] ?? ['An Giang', 'Tây Ninh', 'Bình Thuận'];
  }

  String _weekdayLabel(DateTime d) {
    switch (d.weekday) {
      case DateTime.monday:
        return 'Thứ 2';
      case DateTime.tuesday:
        return 'Thứ 3';
      case DateTime.wednesday:
        return 'Thứ 4';
      case DateTime.thursday:
        return 'Thứ 5';
      case DateTime.friday:
        return 'Thứ 6';
      case DateTime.saturday:
        return 'Thứ 7';
      case DateTime.sunday:
        return 'Chủ Nhật';
      default:
        return '';
    }
  }

  String _formatDateDisplay(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd / $mm / ${d.year}';
  }

  String _formatDateUrl(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd-$mm-${d.year}';
  }

  String _formatDateQuery(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }

  List<String> _dateCandidates(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final dayNoPad = d.day.toString();
    final monthNoPad = d.month.toString();
    final yy = (d.year % 100).toString().padLeft(2, '0');
    return [
      '$dd/$mm/${d.year}',
      '$dd-$mm-${d.year}',
      '$dayNoPad/$monthNoPad/${d.year}',
      '$dayNoPad-$monthNoPad-${d.year}',
      '$dd/$mm/$yy',
    ];
  }

  String _prizeMoney(String giai) {
    switch (giai) {
      case 'G8':
        return '100k';
      case 'G7':
        return '200k';
      case 'G6':
        return '400k';
      case 'G5':
        return '1tr';
      case 'G4':
        return '3tr';
      case 'G3':
        return '10tr';
      case 'G2':
        return '15tr';
      case 'G1':
        return '30tr';
      case 'ĐB':
        return '2 tỷ';
      default:
        return '';
    }
  }

  int _expectedDigitLength(String giai) {
    switch (giai) {
      case 'G8':
        return 2;
      case 'G7':
        return 3;
      case 'G6':
      case 'G5':
        return 4;
      case 'G4':
      case 'G3':
      case 'G2':
      case 'G1':
        return 5;
      case 'ĐB':
        return 6;
      default:
        return 0;
    }
  }

  String? _detectPrize(String rawLabel) {
    final cleaned = rawLabel
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s\.\:\-\(\)\[\]]+'), '');
    if (cleaned.isEmpty) return null;

    if (cleaned.contains('đặcbiệt') ||
        cleaned.contains('dacbiet') ||
        cleaned == 'đb' ||
        cleaned == 'gđb' ||
        cleaned == 'db' ||
        cleaned == 'gdb' ||
        cleaned.startsWith('đb') ||
        cleaned.startsWith('gđb')) {
      return 'ĐB';
    }
    if (cleaned.contains('giảinhất') || cleaned == 'g1' || cleaned == '1') {
      return 'G1';
    }
    if (cleaned.contains('giảinhì') || cleaned == 'g2' || cleaned == '2') {
      return 'G2';
    }
    if (cleaned.contains('giảiba') || cleaned == 'g3' || cleaned == '3') {
      return 'G3';
    }
    if (cleaned.contains('giảitư') || cleaned == 'g4' || cleaned == '4') {
      return 'G4';
    }
    if (cleaned.contains('giảinăm') || cleaned == 'g5' || cleaned == '5') {
      return 'G5';
    }
    if (cleaned.contains('giảisáu') || cleaned == 'g6' || cleaned == '6') {
      return 'G6';
    }
    if (cleaned.contains('giảibảy') || cleaned == 'g7' || cleaned == '7') {
      return 'G7';
    }
    if (cleaned.contains('giảitám') || cleaned == 'g8' || cleaned == '8') {
      return 'G8';
    }
    return null;
  }

  List<String> _extractNumbersForPrize(dynamic cellElement, String prize) {
    final expectedLen = _expectedDigitLength(prize);
    final childNodes = cellElement.querySelectorAll('span, div, p, b, strong, li');
    final List<String> rawPieces = [];

    if (childNodes.isNotEmpty) {
      for (final node in childNodes) {
        if (node.children.isEmpty) {
          rawPieces.add(node.text.toString());
        }
      }
    }
    if (rawPieces.isEmpty) {
      rawPieces.add(cellElement.text.toString());
    }

    final List<String> result = [];
    for (final String piece in rawPieces) {
      final List<String> tokens = piece
          .split(RegExp(r'[\s\-,;|/•]+'))
          .map((String t) => t.replaceAll(RegExp(r'[^0-9]'), ''))
          .where((String d) => d.isNotEmpty)
          .toList();

      for (final String digits in tokens) {
        if (expectedLen > 0 &&
            digits.length > expectedLen &&
            digits.length % expectedLen == 0) {
          for (int i = 0; i < digits.length; i += expectedLen) {
            result.add(digits.substring(i, i + expectedLen));
          }
        } else if (digits.length >= 2) {
          result.add(digits);
        }
      }
    }
    return result;
  }

  String _normalizeStation(String s) {
    return s
        .toLowerCase()
        .replaceAll('.', '')
        .replaceAll('tp hcm', 'tphcm')
        .replaceAll('hồ chí minh', 'tphcm')
        .replaceAll('ho chi minh', 'tphcm')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  List _parseXsmnHtml(String htmlBody, {bool requireDateMatch = true}) {
    final doc = html_parser.parse(htmlBody);
    final tables = doc.querySelectorAll('table');
    final stationNorm = _normalizeStation(selectedStation);
    final List<String> dateKeys = _dateCandidates(selectedDate)
        .map((String e) => e.toLowerCase())
        .toList();
    var bestResult = [];

    for (final table in tables) {
      final tableNorm = _normalizeStation(table.text);
      final hasStation = tableNorm.contains(stationNorm);
      if (!hasStation) continue;

      final parentText = (table.parent?.text ?? '').toLowerCase();
      final grandParentText = (table.parent?.parent?.text ?? '').toLowerCase();
      final combinedContext = '$tableNorm $parentText $grandParentText';
      final hasDate = dateKeys.any((String dk) => combinedContext.contains(dk));

      if (requireDateMatch && !hasDate) continue;

      final foundByPrize = {};
      final rows = table.querySelectorAll('tr');

      int? stationColIndex;
      for (final tr in rows) {
        final headerCells = tr.querySelectorAll('th, td');
        for (int i = 0; i < headerCells.length; i++) {
          final hNorm = _normalizeStation(headerCells[i].text);
          if (hNorm.contains(stationNorm)) {
            stationColIndex = i;
            break;
          }
        }
        if (stationColIndex != null) break;
      }

      for (final tr in rows) {
        final cells = tr.querySelectorAll('th, td');
        if (cells.isEmpty) continue;

        final prize = _detectPrize(cells.first.text);
        if (prize == null) continue;

        final List<String> nums = [];
        if (stationColIndex != null && stationColIndex < cells.length) {
          nums.addAll(_extractNumbersForPrize(cells[stationColIndex], prize));
        } else if (cells.length == 2) {
          nums.addAll(_extractNumbersForPrize(cells[1], prize));
        }

        if (nums.isNotEmpty) {
          final currentList = [];
          final existing = foundByPrize[prize];
          if (existing is List) {
            for (final v in existing) {
              currentList.add(v.toString());
            }
          }
          currentList.addAll(nums);
          foundByPrize[prize] = currentList;
        }
      }

      const ordered = ['G8', 'G7', 'G6', 'G5', 'G4', 'G3', 'G2', 'G1', 'ĐB'];
      final candidate = [];
      for (final g in ordered) {
        final list = foundByPrize[g];
        if (list is List && list.isNotEmpty) {
          final items = [];
          for (final v in list) {
            items.add(v.toString());
          }
          candidate.add({
            'giai': g,
            'so': items.join(' • '),
            'tien': _prizeMoney(g),
          });
        }
      }

      if (candidate.length >= 8) {
        if (candidate.length == 9) return candidate;
        if (candidate.length > bestResult.length) {
          bestResult = candidate;
        }
      }
    }

    return bestResult;
  }

  Future<void> _fetchLotteryResults() async {
    setState(() {
      hasSearched = true;
      isLoading = true;
      statusNote = null;
      errorMessage = null;
      lotteryResults = [];
    });

    final headers = {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36',
    };

    final dateUrl =
        'https://xosodaiphat.com/xsmn-${_formatDateUrl(selectedDate)}.html';
    final mainUrl = 'https://xosodaiphat.com/xsmn-xo-so-mien-nam.html';
    final dateParam = _formatDateQuery(selectedDate);
    final stationParam = Uri.encodeComponent(selectedStation);

    try {
      var parsed = [];

      try {
        final respByDate = await http
            .get(Uri.parse(dateUrl), headers: headers)
            .timeout(const Duration(seconds: 10));
        if (respByDate.statusCode == 200) {
          parsed = _parseXsmnHtml(respByDate.body, requireDateMatch: false);
        }
      } catch (_) {}

      if (parsed.length < 9) {
        final respMain = await http
            .get(Uri.parse(mainUrl), headers: headers)
            .timeout(const Duration(seconds: 12));
        if (respMain.statusCode == 200) {
          final fromMain = _parseXsmnHtml(respMain.body, requireDateMatch: true);
          if (fromMain.length > parsed.length) {
            parsed = fromMain;
          }
        }
      }

      if (parsed.isEmpty) {
        try {
          final uri = Uri.parse(
              'https://xosodaiphat.com/xsmn.html?date=$dateParam&station=$stationParam');
          final response = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 12));
          if (response.statusCode == 200 &&
              response.body.trim().startsWith('{')) {
            final decoded = jsonDecode(response.body);
            if (decoded is Map && decoded['rows'] is List) {
              final jsonRows = [];
              for (final item in (decoded['rows'] as List)) {
                if (item is Map) {
                  final giai = '${item['giai'] ?? ''}';
                  final so = '${item['so'] ?? ''}';
                  if (giai.isNotEmpty && so.isNotEmpty) {
                    jsonRows.add({
                      'giai': giai,
                      'so': so,
                      'tien': _prizeMoney(giai),
                    });
                  }
                }
              }
              if (jsonRows.isNotEmpty) {
                parsed = jsonRows;
              }
            }
          }
        } catch (_) {}
      }

      if (parsed.isEmpty) {
        setState(() {
          isLoading = false;
          lotteryResults = [];
          statusNote =
              'Chưa có kết quả cho đài $selectedStation ngày ${_formatDateDisplay(selectedDate)} (${_weekdayLabel(selectedDate)}) trên trang nguồn.';
        });
        return;
      }

      setState(() {
        lotteryResults = parsed;
        isLoading = false;
        statusNote = parsed.length == 9
            ? 'Đã trích xuất đủ 9/9 giải từ xosodaiphat.com'
            : 'Đã trích xuất ${parsed.length}/9 giải từ xosodaiphat.com';
      });
    } catch (e) {
      setState(() {
        isLoading = false;
        errorMessage = 'Lỗi lấy kết quả: $e';
        lotteryResults = [];
        statusNote = 'Không tải được dữ liệu trực tiếp: $e';
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked != null) {
      final validStations = _stationsForDate(picked);
      setState(() {
        selectedDate = picked;
        if (!validStations.contains(selectedStation)) {
          selectedStation = validStations.first;
        }
        hasSearched = false;
        statusNote = null;
        errorMessage = null;
        lotteryResults = [];
      });
    }
  }

  void _pickStation() {
    final dayStations = _stationsForDate(selectedDate);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF13323B),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  'Đài quay ${_weekdayLabel(selectedDate)} (${_formatDateDisplay(selectedDate)})',
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const Divider(color: Colors.white12, height: 1),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: dayStations.length,
                  itemBuilder: (context, index) {
                    final name = dayStations[index];
                    final active = name == selectedStation;
                    return ListTile(
                      title: Text(
                        name,
                        style: TextStyle(
                          color: active ? const Color(0xFFFFD700) : Colors.white,
                          fontWeight:
                              active ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing: active
                          ? const Icon(Icons.check, color: Color(0xFFFFD700))
                          : null,
                      onTap: () {
                        setState(() {
                          selectedStation = name;
                          hasSearched = false;
                          statusNote = null;
                          errorMessage = null;
                          lotteryResults = [];
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F252D),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: const Color(0xFF13323B),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.redAccent,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text('🎟️', style: TextStyle(fontSize: 13)),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            'DÒ SỐ',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            'v5.8 Pro • Lịch chuẩn XSMN',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 9.5),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: isLoading ? null : _fetchLotteryResults,
                        child: const Icon(Icons.refresh,
                            color: Colors.white70, size: 18),
                      ),
                      const SizedBox(width: 14),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            currentIndex = 1;
                          });
                        },
                        child: const Icon(Icons.settings,
                            color: Colors.white70, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (showBanner)
              Container(
                color: const Color(0xFFFFF3CD),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: const [
                          Text('🔥 ', style: TextStyle(fontSize: 11)),
                          Expanded(
                            child: Text(
                              'VIP COFFEE – Liên hệ QC: 0819914199',
                              style: TextStyle(
                                color: Color(0xFF856404),
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFC107),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'LIÊN HỆ',
                        style: TextStyle(
                          color: Colors.black87,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          showBanner = false;
                        });
                      },
                      child: const Icon(Icons.close,
                          size: 13, color: Color(0xFF856404)),
                    ),
                  ],
                ),
              ),
            Expanded(child: _buildCurrentTab()),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 5),
              color: const Color(0xFF0C1D23),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildNavItem(Icons.search, 'Dò ngay', 0),
                  _buildNavItem(Icons.calendar_month, 'Lịch quay', 1),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentTab() {
    if (currentIndex == 1) {
      return _buildScheduleTab();
    }
    return _buildLookupTab();
  }

  Widget _buildLookupTab() {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(10, 6, 10, 5),
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xFF183B46),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ngày (${_weekdayLabel(selectedDate)})',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 10.5),
                        ),
                        const SizedBox(height: 2),
                        InkWell(
                          onTap: _pickDate,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDateDisplay(selectedDate),
                                  style: const TextStyle(
                                      color: Colors.black87, fontSize: 11.5),
                                ),
                                const Icon(Icons.calendar_today,
                                    size: 13, color: Colors.grey),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Đài quay',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 10.5),
                        ),
                        const SizedBox(height: 2),
                        InkWell(
                          onTap: _pickStation,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    selectedStation,
                                    style: const TextStyle(
                                        color: Colors.black87, fontSize: 11.5),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down,
                                    size: 16, color: Colors.grey),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: isLoading ? null : _fetchLotteryResults,
                  icon: isLoading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.search, size: 16),
                  label: Text(
                    isLoading ? 'Đang dò kết quả...' : 'Dò kết quả ngay',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00A884),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6)),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Text(
              errorMessage!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 10.5),
              textAlign: TextAlign.center,
            ),
          ),
        if (statusNote != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Text(
              statusNote!,
              style: const TextStyle(color: Colors.amber, fontSize: 10.5),
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(
          child: !hasSearched
              ? const Center(
                  child: Text(
                    'Chọn ngày & đài quay rồi bấm "Dò kết quả ngay"',
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                )
              : lotteryResults.isEmpty
                  ? const SizedBox.shrink()
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      itemCount: lotteryResults.length,
                      itemBuilder: (context, index) {
                        final item = lotteryResults[index];
                        final isSpecial = item['giai'] == 'ĐB';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 5),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: isSpecial
                                ? const Color(0xFF3A1D24)
                                : const Color(0xFF13323B),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isSpecial
                                  ? Colors.redAccent
                                  : Colors.white12,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '${item['giai']}',
                                  style: TextStyle(
                                    color: isSpecial
                                        ? const Color(0xFFFFD700)
                                        : Colors.tealAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  '${item['so']}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isSpecial
                                        ? const Color(0xFFFFD700)
                                        : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: isSpecial ? 15 : 13,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 48,
                                child: Text(
                                  '${item['tien']}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildScheduleTab() {
    final days = [
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
      DateTime.saturday,
      DateTime.sunday,
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: days.length,
      itemBuilder: (context, index) {
        final weekday = days[index];
        final stations = weeklySchedule[weekday] ?? [];
        final sampleDate = DateTime(2026, 12, 7 + index);
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF13323B),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 72,
                child: Text(
                  _weekdayLabel(sampleDate),
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  stations.join(' • '),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final active = currentIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          currentIndex = index;
        });
      },
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: active ? const Color(0xFFFFD700) : Colors.white60,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: active ? const Color(0xFFFFD700) : Colors.white60,
              fontWeight: active ? FontWeight.bold : FontWeight.normal,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
