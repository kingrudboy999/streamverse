import 'package:flutter/material.dart';

import '../models/title_item.dart';
import '../services/archive_service.dart';
import '../theme.dart';
import 'poster_card.dart';

/// A titled, horizontally-scrolling row of posters backed by a lazy query.
class ContentRow extends StatefulWidget {
  final String title;
  final String query;
  final String sort;
  final ArchiveService service;
  final VoidCallback? onSeeAll;

  const ContentRow({
    super.key,
    required this.title,
    required this.query,
    required this.service,
    this.sort = 'downloads desc',
    this.onSeeAll,
  });

  @override
  State<ContentRow> createState() => _ContentRowState();
}

class _ContentRowState extends State<ContentRow> {
  late Future<List<TitleItem>> _future;

  @override
  void initState() {
    super.initState();
    _future =
        widget.service.search(widget.query, rows: 24, sort: widget.sort);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<TitleItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _skeleton();
        }
        final items = snapshot.data ?? const [];
        if (items.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (widget.onSeeAll != null)
                    TextButton(
                      onPressed: widget.onSeeAll,
                      child: const Text('All ›', style: TextStyle(color: kMuted, fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 234,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => PosterCard(item: items[i]),
              ),
            ),
            const SizedBox(height: 10),
          ],
        );
      },
    );
  }

  Widget _skeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Container(
            width: 160,
            height: 18,
            decoration: BoxDecoration(
              color: kSurfaceAlt,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        SizedBox(
          height: 234,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: 6,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, __) => Container(
              width: 132,
              decoration: BoxDecoration(
                color: kSurfaceAlt,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}
