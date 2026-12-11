import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'main.dart'; // To access AppColors
import 'news_article_screen.dart';
import 'news_service.dart';

class AllNewsFeedsScreen extends StatefulWidget {
  final bool isSuperadmin;
  final String? userRole;

  const AllNewsFeedsScreen({
    super.key,
    this.isSuperadmin = false,
    this.userRole,
  });

  @override
  State<AllNewsFeedsScreen> createState() => _AllNewsFeedsScreenState();
}

class _AllNewsFeedsScreenState extends State<AllNewsFeedsScreen> {
  List<NewsArticleItem> _articles = [];
  List<NewsArticleItem> _filteredArticles = [];
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();

  bool _sessionIsSuperAdmin = false;
  String? _sessionRole;

  bool get _isOnlySuperAdmin {
    if (widget.userRole != null) {
      return widget.userRole!.toLowerCase() == 'superadmin';
    }
    if (_sessionRole != null) {
      return _sessionRole!.toLowerCase() == 'superadmin';
    }
    return widget.isSuperadmin || _sessionIsSuperAdmin;
  }

  @override
  void initState() {
    super.initState();
    _loadSessionFromPrefs();
    _loadLiveNews();
  }

  Future<void> _loadSessionFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? role = prefs.getString('role');
      final bool isSuper = prefs.getBool('is_superadmin') ?? false;

      if (mounted) {
        setState(() {
          _sessionRole = role;
          _sessionIsSuperAdmin = isSuper || (role?.toLowerCase() == 'superadmin');
        });
      }
    } catch (_) {}
  }

  Future<void> _loadLiveNews() async {
    setState(() => _isLoading = true);
    final list = await NewsService.fetchHousingFeeds(forceRefresh: true);
    if (mounted) {
      setState(() {
        _articles = list;
        _filteredArticles = list;
        _isLoading = false;
      });
      _filterArticles(_searchController.text);
    }
  }

  void _filterArticles(String query) {
    if (query.trim().isEmpty) {
      setState(() => _filteredArticles = List.from(_articles));
      return;
    }
    final q = query.trim().toLowerCase();
    setState(() {
      _filteredArticles = _articles.where((a) {
        return a.title.toLowerCase().contains(q) ||
            a.description.toLowerCase().contains(q) ||
            a.sourceName.toLowerCase().contains(q) ||
            a.category.toLowerCase().contains(q);
      }).toList();
    });
  }

  Future<void> _openWebBrowser(String urlStr) async {
    if (urlStr.isEmpty) return;
    try {
      final uri = Uri.parse(urlStr);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opening news link: $urlStr'), backgroundColor: AppColors.primaryGreen),
        );
      }
    }
  }

  void _showApiKeyConfigModal(BuildContext context) async {
    final String currentKey = await NewsService.getActiveApiKey();
    final keyCtrl = TextEditingController(text: currentKey);

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(ctx).size.height * 0.65,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(height: 4, width: 40, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.key, color: AppColors.primaryGreen, size: 26),
                      SizedBox(width: 10),
                      Text('Configure newsdata.io API Key', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textDark)),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.lightGreenSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('How to get a 100% Free API Key:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.primaryGreen)),
                          SizedBox(height: 4),
                          Text('1. Go to https://newsdata.io/register in your web browser.', style: TextStyle(fontSize: 12, color: AppColors.textDark)),
                          Text('2. Create a free account (takes 30 seconds).', style: TextStyle(fontSize: 12, color: AppColors.textDark)),
                          Text('3. Copy your API key from the Dashboard and paste it below.', style: TextStyle(fontSize: 12, color: AppColors.textDark)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    const Text('Your newsdata.io API Key *', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: keyCtrl,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 13, color: AppColors.textDark),
                      decoration: InputDecoration(
                        hintText: 'e.g. pub_123456789abcdef...',
                        filled: true,
                        fillColor: AppColors.appBackground,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 24),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final newKey = keyCtrl.text.trim();
                          if (newKey.isNotEmpty) {
                            await NewsService.saveApiKey(newKey);
                            if (mounted) Navigator.pop(ctx);
                            _loadLiveNews();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.check_circle_outline, size: 20),
                        label: const Text('Save Key & Refresh Live News', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F5),
      body: Column(
        children: [
          _buildHeader(context),
          _buildSearchField(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadLiveNews,
              color: AppColors.primaryGreen,
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: AppColors.primaryGreen))
                  : (_filteredArticles.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 100),
                            Center(child: Text('No news articles found for your query.', style: TextStyle(color: AppColors.textMuted))),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16).copyWith(bottom: 40),
                          itemCount: _filteredArticles.length,
                          separatorBuilder: (c, i) => const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final article = _filteredArticles[index];
                            final bool hasImg = article.imageUrl.isNotEmpty && article.imageUrl.startsWith('http');

                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4)],
                              ),
                              child: InkWell(
                                onTap: () {
                                  if (article.link.startsWith('http')) {
                                    _openWebBrowser(article.link);
                                  } else {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => NewsArticleScreen(article: article),
                                      ),
                                    );
                                  }
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.all(14.0),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          width: 90,
                                          height: 90,
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [AppColors.headerDark, AppColors.primaryGreen],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                          ),
                                          child: hasImg
                                              ? Image.network(
                                                  article.imageUrl,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (c, e, s) => const Center(child: Icon(Icons.newspaper, color: Colors.white, size: 28)),
                                                )
                                              : const Center(child: Icon(Icons.newspaper, color: Colors.white, size: 28)),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(color: AppColors.limeGreen, borderRadius: BorderRadius.circular(4)),
                                                  child: Text(
                                                    article.category,
                                                    style: const TextStyle(color: AppColors.headerDark, fontSize: 9, fontWeight: FontWeight.bold),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    article.sourceName,
                                                    style: const TextStyle(color: AppColors.primaryGreen, fontSize: 11, fontWeight: FontWeight.bold),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              article.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.textDark, height: 1.3),
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(article.pubDate, style: const TextStyle(color: AppColors.textMuted, fontSize: 10)),
                                                Row(
                                                  children: const [
                                                    Text('Open Link', style: TextStyle(color: AppColors.primaryGreen, fontWeight: FontWeight.bold, fontSize: 11)),
                                                    SizedBox(width: 2),
                                                    Icon(Icons.open_in_new, size: 12, color: AppColors.primaryGreen),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        )),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 60, left: 16, right: 16, bottom: 20),
      decoration: const BoxDecoration(
        color: AppColors.headerDark,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'More Feeds & Regional News',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 2),
                Text(
                  'Live Feeds • Pull to Refresh',
                  style: TextStyle(color: AppColors.limeGreen, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          if (_isOnlySuperAdmin)
            IconButton(
              onPressed: () => _showApiKeyConfigModal(context),
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.key, color: AppColors.limeGreen, size: 20),
              ),
              tooltip: 'Configure API Key',
            ),
          IconButton(
            onPressed: _loadLiveNews,
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.refresh, color: AppColors.limeGreen, size: 20),
            ),
            tooltip: 'Refresh Live Feeds',
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.all(16.0).copyWith(bottom: 8),
      child: TextField(
        controller: _searchController,
        onChanged: _filterArticles,
        decoration: InputDecoration(
          hintText: 'Search news by title, category, or source...',
          hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: Colors.grey, size: 20),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.grey),
                  onPressed: () {
                    _searchController.clear();
                    _filterArticles('');
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
        ),
      ),
    );
  }
}
