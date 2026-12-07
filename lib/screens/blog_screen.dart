import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/blog_articles.dart';
import '../services/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class BlogScreen extends StatefulWidget {
  const BlogScreen({super.key});

  @override
  State<BlogScreen> createState() => _BlogScreenState();
}

class _BlogScreenState extends State<BlogScreen> {
  String _category = blogCategories.first;
  String _query = '';
  bool _onlySaved = false;
  Set<String> _saved = {};

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _saved = (prefs.getStringList(PrefKeys.savedArticles) ?? []).toSet());
  }

  Future<void> _toggleSaved(String id) async {
    setState(() => _saved.contains(id) ? _saved.remove(id) : _saved.add(id));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(PrefKeys.savedArticles, _saved.toList());
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final articles = blogArticles.where((a) {
      if (_onlySaved && !_saved.contains(a.id)) return false;
      if (_category != 'Sve' && a.category != _category) return false;
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) ||
          a.summary.toLowerCase().contains(q) ||
          a.body.toLowerCase().contains(q);
    }).toList();

    return LargeTitlePage(
      title: 'Blog',
      subtitle: 'Znanje koje štiti - dostupno i bez interneta.',
      actions: [
        IconButton(
          tooltip: _onlySaved ? 'Prikaži sve članke' : 'Prikaži sačuvane članke',
          isSelected: _onlySaved,
          icon: const Icon(Icons.bookmark_border),
          selectedIcon: const Icon(Icons.bookmark),
          onPressed: () => setState(() => _onlySaved = !_onlySaved),
        ),
      ],
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SearchBar(
                  hintText: 'Pretraži članke',
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final c in blogCategories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (articles.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(32),
            sliver: SliverToBoxAdapter(
              child: Text('Nema članaka za odabrani filter.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant)),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.builder(
            itemCount: articles.length,
            itemBuilder: (context, i) {
              final a = articles[i];
              final saved = _saved.contains(a.id);
              return Card(
                child: InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => ArticleScreen(
                      article: a,
                      saved: saved,
                      onToggleSaved: () => _toggleSaved(a.id),
                    ),
                  )),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: context.colors.secondaryContainer,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(a.category,
                                  style: context.text.labelMedium
                                      ?.copyWith(color: context.colors.onSecondaryContainer)),
                            ),
                            const SizedBox(width: 8),
                            Text('${a.readMinutes} min čitanja',
                                style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                            const Spacer(),
                            if (saved)
                              Icon(Icons.bookmark, color: context.colors.primary, size: 18, semanticLabel: 'Sačuvano'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(a.title, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        Text(a.summary,
                            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class ArticleScreen extends StatefulWidget {
  final BlogArticle article;
  final bool saved;
  final VoidCallback onToggleSaved;

  const ArticleScreen({
    super.key,
    required this.article,
    required this.saved,
    required this.onToggleSaved,
  });

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  late bool _saved = widget.saved;

  List<Widget> _renderBody(BuildContext context, String body) {
    final bodyStyle = context.text.bodyLarge?.copyWith(height: 1.6);
    final widgets = <Widget>[];
    for (final raw in body.trim().split('\n')) {
      final line = raw.trimRight();
      if (line.isEmpty) {
        widgets.add(const SizedBox(height: 8));
      } else if (line.startsWith('## ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Semantics(
            header: true,
            child: Text(line.substring(3),
                style: context.text.titleLarge?.copyWith(color: context.colors.primary, fontWeight: FontWeight.w600)),
          ),
        ));
      } else if (line.startsWith('- ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, right: 10),
                child: Icon(Icons.circle, size: 7, color: context.colors.primary),
              ),
              Expanded(child: Text(line.substring(2), style: bodyStyle)),
            ],
          ),
        ));
      } else {
        widgets.add(Text(line, style: bodyStyle));
      }
    }
    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.article;
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: _saved ? 'Ukloni iz sačuvanih' : 'Sačuvaj članak',
            isSelected: _saved,
            icon: const Icon(Icons.bookmark_border),
            selectedIcon: const Icon(Icons.bookmark),
            onPressed: () {
              widget.onToggleSaved();
              setState(() => _saved = !_saved);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(a.category.toUpperCase(),
              style: context.text.labelMedium?.copyWith(
                  color: context.colors.primary, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Semantics(
            header: true,
            child: Text(a.title, style: context.text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 6),
          Text('${a.readMinutes} min čitanja',
              style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          const Divider(height: 30),
          ..._renderBody(context, a.body),
          const SizedBox(height: 24),
          SectionCard(
            color: context.colors.secondaryContainer,
            child: Row(
              children: [
                Icon(Icons.support_agent, color: context.colors.onSecondaryContainer, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Trebate razgovor? SOS linija 1265 (FBiH) ili 1264 (RS) - besplatno, 24/7. U neposrednoj opasnosti zovite 122.',
                    style: context.text.bodyMedium?.copyWith(
                        color: context.colors.onSecondaryContainer, fontWeight: FontWeight.w600),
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
