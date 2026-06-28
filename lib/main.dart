import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const FinanceApp());
}

class FinanceApp extends StatelessWidget {
  const FinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '期货期权行情',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        scaffoldBackgroundColor: const Color(0xFFF3F6FA),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [
          MarketPage(),
          WatchlistPage(),
          ProfilePage(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: index,
        selectedItemColor: const Color(0xFF0F766E),
        onTap: (value) => setState(() => index = value),
        items: const [
          BottomNavigationBarItem(icon: ImageIcon(AssetImage('assets/images/tab_market.png')), label: '行情'),
          BottomNavigationBarItem(icon: ImageIcon(AssetImage('assets/images/tab_watchlist.png')), label: '自选'),
          BottomNavigationBarItem(icon: ImageIcon(AssetImage('assets/images/tab_profile.png')), label: '我的'),
        ],
      ),
    );
  }
}

enum ContractKind { future, option }

class FOContract {
  FOContract({
    required this.symbol,
    required this.name,
    required this.exchange,
    required this.kind,
    this.lastPrice = '--',
    this.changeText = '--',
    this.changePercentText = '--',
    this.volumeText = '--',
    this.settlementText = '--',
    this.tradingDay = '--',
    this.quoteTime = '--',
  });

  final String symbol;
  final String name;
  final String exchange;
  final ContractKind kind;
  final String lastPrice;
  final String changeText;
  final String changePercentText;
  final String volumeText;
  final String settlementText;
  final String tradingDay;
  final String quoteTime;

  FOContract copyWith({
    String? name,
    String? lastPrice,
    String? changeText,
    String? changePercentText,
    String? volumeText,
    String? settlementText,
    String? tradingDay,
    String? quoteTime,
  }) {
    return FOContract(
      symbol: symbol,
      name: name ?? this.name,
      exchange: exchange,
      kind: kind,
      lastPrice: lastPrice ?? this.lastPrice,
      changeText: changeText ?? this.changeText,
      changePercentText: changePercentText ?? this.changePercentText,
      volumeText: volumeText ?? this.volumeText,
      settlementText: settlementText ?? this.settlementText,
      tradingDay: tradingDay ?? this.tradingDay,
      quoteTime: quoteTime ?? this.quoteTime,
    );
  }

  static final defaultFutures = [
    FOContract(symbol: 'nf_SC0', name: '上海原油连续', exchange: '上期能源', kind: ContractKind.future),
    FOContract(symbol: 'nf_AU0', name: '沪金连续', exchange: '上期所', kind: ContractKind.future),
    FOContract(symbol: 'nf_RB0', name: '螺纹钢连续', exchange: '上期所', kind: ContractKind.future),
    FOContract(symbol: 'nf_CU0', name: '沪铜连续', exchange: '上期所', kind: ContractKind.future),
    FOContract(symbol: 'nf_M0', name: '豆粕连续', exchange: '大商所', kind: ContractKind.future),
    FOContract(symbol: 'nf_Y0', name: '豆油连续', exchange: '大商所', kind: ContractKind.future),
    FOContract(symbol: 'nf_IF0', name: '沪深300股指连续', exchange: '中金所', kind: ContractKind.future),
    FOContract(symbol: 'nf_IH0', name: '上证50股指连续', exchange: '中金所', kind: ContractKind.future),
    FOContract(symbol: 'nf_IC0', name: '中证500股指连续', exchange: '中金所', kind: ContractKind.future),
  ];

  static final defaultOptionSources = [
    FOContract(symbol: 'SHFE_OPTIONS', name: '上期所期权日行情', exchange: '上期所', kind: ContractKind.option),
    FOContract(symbol: 'DCE_OPTIONS', name: '大商所期权日行情', exchange: '大商所', kind: ContractKind.option),
    FOContract(symbol: 'CZCE_OPTIONS', name: '郑商所期权日行情', exchange: '郑商所', kind: ContractKind.option),
    FOContract(symbol: 'CFFEX_OPTIONS', name: '中金所期权日行情', exchange: '中金所', kind: ContractKind.option),
  ];

  static FOContract? defaultContract(String symbol) {
    for (final contract in defaultFutures) {
      if (contract.symbol == symbol) return contract;
    }
    return null;
  }
}

class WatchlistStore extends ChangeNotifier {
  static const key = 'FOWatchlistSymbolsKey';
  final List<String> symbols = [];

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    symbols
      ..clear()
      ..addAll(prefs.getStringList(key) ?? []);
    notifyListeners();
  }

  bool contains(String symbol) => symbols.contains(symbol);

  Future<void> toggle(String symbol) async {
    contains(symbol) ? symbols.remove(symbol) : symbols.add(symbol);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, symbols);
    notifyListeners();
  }

  Future<void> remove(String symbol) async {
    symbols.remove(symbol);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, symbols);
    notifyListeners();
  }
}

final watchlistStore = WatchlistStore();

class QuoteService {
  Future<List<FOContract>> fetchQuotes(List<FOContract> contracts) async {
    final futures = contracts.where((item) => item.kind == ContractKind.future).toList();
    if (futures.isEmpty) return [];

    final symbols = futures.map((item) => item.symbol).join(',');
    final uri = Uri.parse('https://hq.sinajs.cn/list=$symbols');
    final client = HttpClient();
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.refererHeader, 'https://finance.sina.com.cn/');
      request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0 Flutter FinanceApp');
      final response = await request.close();
      final bytes = await consolidateBytes(response);
      final payload = utf8.decode(bytes, allowMalformed: true);
      final parsed = _parse(payload, futures);
      return parsed.isEmpty ? futures : parsed;
    } finally {
      client.close();
    }
  }

  Future<List<int>> consolidateBytes(HttpClientResponse response) {
    final completer = Completer<List<int>>();
    final bytes = <int>[];
    response.listen(bytes.addAll, onDone: () => completer.complete(bytes), onError: completer.completeError);
    return completer.future;
  }

  List<FOContract> _parse(String payload, List<FOContract> baseContracts) {
    final baseBySymbol = {for (final item in baseContracts) item.symbol: item};
    final regex = RegExp(r'var hq_str_([^=]+)="([^"]*)";');
    return regex.allMatches(payload).map((match) {
      final base = baseBySymbol[match.group(1)];
      if (base == null) return null;
      return _fill(base, (match.group(2) ?? '').split(','));
    }).whereType<FOContract>().toList();
  }

  FOContract _fill(FOContract contract, List<String> fields) {
    if (fields.isEmpty) return contract;
    final firstFieldIsName = double.tryParse(fields.first) == null;
    if (firstFieldIsName) {
      return _withChange(
        contract.copyWith(
          lastPrice: _field(fields, 8, _field(fields, 7, '--')),
          volumeText: _field(fields, 13, '--'),
          tradingDay: _field(fields, 17, '--'),
          settlementText: _field(fields, 10, '--'),
          quoteTime: _field(fields, 1, '--'),
        ),
        _field(fields, 8, '0'),
        _field(fields, 10, '0'),
      );
    }
    return _withChange(
      contract.copyWith(
        lastPrice: _field(fields, 3, '--'),
        volumeText: _field(fields, 4, '--'),
        settlementText: _field(fields, 7, '--'),
        tradingDay: _field(fields, 37, '--'),
        quoteTime: _field(fields, 38, '--'),
      ),
      _field(fields, 3, '0'),
      _field(fields, 7, '0'),
    );
  }

  FOContract _withChange(FOContract contract, String last, String previous) {
    final lastValue = double.tryParse(last) ?? 0;
    final previousValue = double.tryParse(previous) ?? 0;
    if (lastValue <= 0 || previousValue <= 0) return contract.copyWith(changeText: '--', changePercentText: '--');
    final change = lastValue - previousValue;
    return contract.copyWith(
      changeText: '${change >= 0 ? '+' : ''}${change.toStringAsFixed(2)}',
      changePercentText: '${change >= 0 ? '+' : ''}${(change / previousValue * 100).toStringAsFixed(2)}%',
    );
  }

  String _field(List<String> fields, int index, String fallback) {
    if (index >= fields.length) return fallback;
    final value = fields[index].trim();
    return value.isEmpty ? fallback : value;
  }
}

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});

  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  final quoteService = QuoteService();
  var segment = 0;
  var futures = FOContract.defaultFutures;
  var statusText = '新浪实时行情 · 交易所公开数据';

  @override
  void initState() {
    super.initState();
    watchlistStore.load();
    refreshQuotes();
  }

  Future<void> refreshQuotes() async {
    if (segment != 0) return;
    try {
      final quotes = await quoteService.fetchQuotes(futures);
      if (!mounted) return;
      setState(() {
        futures = quotes;
        statusText = '新浪实时行情 · 已更新 ${_timeText()}';
      });
    } catch (_) {
      if (mounted) _showMessage('行情刷新失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final contracts = segment == 0 ? futures : FOContract.defaultOptionSources;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        title: SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('期货')),
            ButtonSegment(value: 1, label: Text('期权')),
          ],
          selected: {segment},
          onSelectionChanged: (value) => setState(() => segment = value.first),
        ),
        actions: [IconButton(onPressed: refreshQuotes, icon: const Icon(Icons.refresh))],
      ),
      body: AnimatedBuilder(
        animation: watchlistStore,
        builder: (context, _) {
          return RefreshIndicator(
            onRefresh: refreshQuotes,
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: contracts.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) return _Header(statusText: statusText);
                final contract = contracts[index - 1];
                if (contract.kind == ContractKind.option) {
                  return _OptionSourceTile(contract: contract);
                }
                return GestureDetector(
                  onTap: () => watchlistStore.toggle(contract.symbol),
                  child: QuoteRow(contract: contract, watchlisted: watchlistStore.contains(contract.symbol), compact: true),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class WatchlistPage extends StatefulWidget {
  const WatchlistPage({super.key});

  @override
  State<WatchlistPage> createState() => _WatchlistPageState();
}

class _WatchlistPageState extends State<WatchlistPage> {
  final quoteService = QuoteService();
  var contracts = <FOContract>[];

  @override
  void initState() {
    super.initState();
    watchlistStore.load().then((_) => reloadWatchlist());
  }

  Future<void> reloadWatchlist() async {
    final saved = watchlistStore.symbols.map(FOContract.defaultContract).whereType<FOContract>().toList();
    if (saved.isEmpty) {
      setState(() => contracts = []);
      return;
    }
    try {
      final quotes = await quoteService.fetchQuotes(saved);
      if (mounted) setState(() => contracts = quotes.isEmpty ? saved : quotes);
    } catch (_) {
      if (mounted) {
        setState(() => contracts = saved);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('自选刷新失败，请稍后重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('自选'),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        actions: [IconButton(onPressed: reloadWatchlist, icon: const Icon(Icons.refresh))],
      ),
      body: RefreshIndicator(
        onRefresh: reloadWatchlist,
        child: contracts.isEmpty
            ? ListView(children: const [SizedBox(height: 180), Center(child: Text('暂无自选，在行情页点选合约添加'))])
            : ListView.builder(
                itemCount: contracts.length,
                itemBuilder: (context, index) {
                  final contract = contracts[index];
                  return Dismissible(
                    key: ValueKey(contract.symbol),
                    onDismissed: (_) async {
                      await watchlistStore.remove(contract.symbol);
                      reloadWatchlist();
                    },
                    child: QuoteRow(contract: contract, watchlisted: true),
                  );
                },
              ),
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('我的'), backgroundColor: Colors.white, foregroundColor: const Color(0xFF111827)),
      body: ListView(
        children: [
          const _SectionTitle('数据源'),
          const _InfoTile(title: '新浪实时行情', subtitle: '用于期货连续合约最新价、涨跌幅、成交量。'),
          const _InfoTile(title: '交易所公开数据', subtitle: '用于合约资料、结算价、历史日行情。'),
          const _SectionTitle('交易所公开数据'),
          ...exchangeLinks.map((item) => _InfoTile(title: item.title, subtitle: item.subtitle, trailing: Icons.chevron_right)),
          const _SectionTitle('风险提示'),
          const _InfoTile(title: '免费行情源稳定性和授权范围有限，正式上线前需要确认交易所或数据商授权。当前数据仅供学习和演示，不构成投资建议。'),
        ],
      ),
    );
  }
}

class QuoteRow extends StatelessWidget {
  const QuoteRow({super.key, required this.contract, required this.watchlisted, this.compact = false});

  final FOContract contract;
  final bool watchlisted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final change = double.tryParse(contract.changeText) ?? 0;
    final trendColor = change > 0 ? const Color(0xFFD93025) : (change < 0 ? const Color(0xFF188038) : const Color(0xFF6B7280));
    return Container(
      height: compact ? 64 : 74,
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: compact ? 2.5 : 5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${watchlisted ? '★ ' : ''}${contract.name}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                  const SizedBox(height: 4),
                  Text('${contract.symbol} · ${contract.exchange} · 量${contract.volumeText}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(contract.lastPrice, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: trendColor, fontFeatures: const [FontFeature.tabularFigures()])),
                const SizedBox(height: 4),
                Container(
                  width: 76,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: trendColor, borderRadius: BorderRadius.circular(4)),
                  child: Text(contract.changePercentText, style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.statusText});

  final String statusText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('期货期权行情', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
          const SizedBox(height: 4),
          Text(statusText, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
        ],
      ),
    );
  }
}

class _OptionSourceTile extends StatelessWidget {
  const _OptionSourceTile({required this.contract});

  final FOContract contract;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2.5),
      child: ListTile(
        tileColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: Text(contract.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('${contract.exchange} · 交易所公开日行情入口'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.title, this.subtitle, this.trailing});

  final String title;
  final String? subtitle;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      tileColor: Colors.white,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF111827))),
      subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
      trailing: trailing == null ? null : Icon(trailing),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Text(title, style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
    );
  }
}

class ExchangeLink {
  const ExchangeLink(this.title, this.subtitle, this.url);
  final String title;
  final String subtitle;
  final String url;
}

const exchangeLinks = [
  ExchangeLink('上期所日行情', '合约资料、结算价、成交量', 'https://www.shfe.com.cn/reports/tradedata/dailyandweeklydata/'),
  ExchangeLink('上期能源日行情', '原油等能源期货期权', 'https://www.ine.cn/reports/tradedata/dailyandweeklydata/'),
  ExchangeLink('大商所日行情', '农产品、化工等期货期权', 'http://www.dce.com.cn/dalianshangpin/xqsj/tjsj26/rtj/rxq/index.html'),
  ExchangeLink('郑商所日行情', '农产品、能源化工等期货期权', 'http://www.czce.com.cn/cn/DFSStaticFiles/Future/'),
  ExchangeLink('中金所日行情', '股指、国债及相关期权', 'https://www.cffex.com.cn/ccpm/'),
];

String _timeText() {
  final now = DateTime.now();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(now.hour)}:${two(now.minute)}:${two(now.second)}';
}
