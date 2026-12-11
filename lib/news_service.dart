import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';

class NewsArticleItem {
  final String title;
  final String description;
  final String content;
  final String imageUrl;
  final String link;
  final String sourceName;
  final String pubDate;
  final String category;

  NewsArticleItem({
    required this.title,
    required this.description,
    required this.content,
    required this.imageUrl,
    required this.link,
    required this.sourceName,
    required this.pubDate,
    required this.category,
  });

  factory NewsArticleItem.fromNewsDataJson(Map<String, dynamic> json) {
    final String linkUrl = (json['link'] ?? json['url'] ?? '').toString();
    final String src = (json['source_id'] ?? json['source_name'] ?? json['source'] ?? 'Live News').toString().toUpperCase();
    final String rawDate = (json['pubDate'] ?? json['publishedAt'] ?? 'Live').toString();

    String formattedDate = 'Today';
    if (rawDate.length >= 10) {
      formattedDate = rawDate.substring(0, 10);
    }

    return NewsArticleItem(
      title: json['title'] ?? 'Live Housing & Regional News',
      description: json['description'] ?? json['snippet'] ?? 'Stay updated with live regional housing society guidelines, property trends, and local news.',
      content: json['content'] ?? json['description'] ?? '',
      imageUrl: (json['image_url'] ?? json['imageUrl'] ?? '').toString(),
      link: linkUrl.isNotEmpty ? linkUrl : 'https://newsdata.io',
      sourceName: src,
      pubDate: formattedDate,
      category: json['category'] != null && (json['category'] as List).isNotEmpty ? json['category'][0].toString().toUpperCase() : 'LIVE NEWS',
    );
  }
}

class NewsService {
  static const String _defaultApiKey = 'pub_0565043ab0a6414dbf865cef8ca713c9';
  static String lastStatus = '';

  static Future<String> getActiveApiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? savedKey = prefs.getString('custom_newsdata_api_key');
      if (savedKey != null && savedKey.trim().isNotEmpty) {
        return savedKey.trim();
      }
    } catch (_) {}
    return _defaultApiKey;
  }

  static Future<void> saveApiKey(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('custom_newsdata_api_key', key.trim());
    } catch (_) {}
  }

  static Future<List<NewsArticleItem>> fetchHousingFeeds({bool forceRefresh = false}) async {
    final apiKey = await getActiveApiKey();
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);

      final uri = Uri.parse(
        'https://newsdata.io/api/1/news?apikey=$apiKey&country=in&language=en',
      );

      final request = await client.getUrl(uri);
      final response = await request.close();

      final stringData = await response.transform(utf8.decoder).join();
      final Map<String, dynamic> json = jsonDecode(stringData);

      if (response.statusCode == 200 && json['status'] == 'success' && json['results'] != null) {
        final List<dynamic> results = json['results'];
        final List<NewsArticleItem> articles = results
            .map((e) => NewsArticleItem.fromNewsDataJson(Map<String, dynamic>.from(e)))
            .where((a) => a.title.isNotEmpty)
            .toList();

        if (articles.isNotEmpty) {
          lastStatus = 'SUCCESS: ${articles.length} live news articles fetched from newsdata.io!';
          return articles;
        }
      } else {
        if (json['results'] != null && json['results']['message'] != null) {
          lastStatus = 'ERROR: ${json['results']['message']}';
        } else {
          lastStatus = 'API Key limit reached or invalid key';
        }
      }
    } catch (e) {
      lastStatus = 'Network error fetching live news';
    }

    return _getFallbackHousingFeeds();
  }

  static List<NewsArticleItem> _getFallbackHousingFeeds() {
    return [
      NewsArticleItem(
        title: 'New Cooperative Housing Society Bye-Laws & Maintenance Guidelines Announced',
        description: 'State housing department releases updated guidelines for society maintenance billing, digital voting, and member dispute resolutions.',
        content: 'The State Housing Department has announced major updates to Cooperative Housing Society (CHS) bye-laws. Key changes include mandatory digital maintenance billing, transparent audit disclosures, streamlined transfer fees, and new rules regarding EV charging infrastructure installation in society parking areas.',
        imageUrl: 'https://images.unsplash.com/photo-1560518883-ce09059eeffa?w=600',
        link: 'https://newsdata.io',
        sourceName: 'Housing Ministry Feeds',
        pubDate: 'Today, 10:30 AM',
        category: 'HOUSING BYE-LAWS',
      ),
      NewsArticleItem(
        title: 'Solar Rooftop & Rainwater Harvesting Mandate for Housing Complexes',
        description: 'Societies adopting green energy & solar rooftop systems eligible for up to 30% subsidy and property tax rebates.',
        content: 'Local municipal corporations have introduced attractive incentives for residential housing societies implementing solar rooftop panels and rainwater harvesting systems. Societies can claim up to 30% capital subsidies along with a 5% rebate on annual municipal property tax bills.',
        imageUrl: 'https://images.unsplash.com/photo-1508873696983-2df515122519?w=600',
        link: 'https://newsdata.io',
        sourceName: 'Green Property News',
        pubDate: 'Yesterday',
        category: 'GREEN SOCIETY',
      ),
      NewsArticleItem(
        title: 'Digital Ledger & Cloud Audit Compliance Made Mandatory for CHS',
        description: 'Housing societies must maintain digital cashbook accounts and audit reports accessible to all registered members.',
        content: 'In a bid to enhance financial transparency in housing societies, the State Registrar of Cooperative Societies has mandated cloud-based digital ledgers. Societies are required to publish monthly income & expenditure statements, bank balances, and audited balance sheets online.',
        imageUrl: 'https://images.unsplash.com/photo-1554224155-8d04cb21cd6c?w=600',
        link: 'https://newsdata.io',
        sourceName: 'Financial Express',
        pubDate: '2 Days Ago',
        category: 'FINANCIAL AUDIT',
      ),
    ];
  }
}
