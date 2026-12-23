import 'package:material_ui/material_ui.dart';

import '../core/constants/app_config.dart';
import '../core/utils/formatters.dart';
import '../models/product_model.dart';

const Color _starGold = Color(0xFFF59E0B);
const Color _starEmpty = Color(0xFFCBD5E1);

class StarRatingDisplay extends StatelessWidget {
  const StarRatingDisplay({
    super.key,
    required this.rating,
    this.count,
    this.starSize = 16,
    this.showNumeric = true,
    this.showEmptyLabel = false,
  });

  final double rating;
  final int? count;
  final double starSize;
  final bool showNumeric;
  final bool showEmptyLabel;

  @override
  Widget build(BuildContext context) {
    final safeCount = count ?? 0;
    if (showEmptyLabel && safeCount == 0) {
      return const Text(
        'No ratings yet',
        style: TextStyle(fontSize: 12, color: AppTheme.muted),
      );
    }

    final clamped = rating.clamp(0.0, 5.0);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(5, (index) {
          final threshold = index + 1;
          final IconData icon;
          final Color color;
          if (clamped >= threshold - 0.24) {
            icon = Icons.star_rounded;
            color = _starGold;
          } else if (clamped >= threshold - 0.75) {
            icon = Icons.star_half_rounded;
            color = _starGold;
          } else {
            icon = Icons.star_outline_rounded;
            color = _starEmpty;
          }
          return Icon(icon, size: starSize, color: color);
        }),
        if (showNumeric) ...[
          const SizedBox(width: 5),
          Text(
            clamped.toStringAsFixed(1),
            style: TextStyle(
              fontSize: starSize * 0.82,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
            ),
          ),
        ],
        if (count != null) ...[
          const SizedBox(width: 3),
          Text(
            '($safeCount)',
            style: TextStyle(
              fontSize: starSize * 0.78,
              color: AppTheme.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class ProductRatingBreakdownCard extends StatelessWidget {
  const ProductRatingBreakdownCard({super.key, required this.product});

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    final total = product.ratingCount;
    final avg = product.ratingAvg.clamp(0.0, 5.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 108,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total > 0 ? avg.toStringAsFixed(1) : '0.0',
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.ink,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 4),
                StarRatingDisplay(
                  rating: avg,
                  starSize: 16,
                  showNumeric: false,
                ),
                const SizedBox(height: 6),
                Text(
                  total == 0
                      ? 'No votes yet'
                      : '$total ${total == 1 ? 'review' : 'reviews'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              children: [5, 4, 3, 2, 1].map((star) {
                final count = product.countForStar(star);
                final ratio = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$star ★',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 7,
                            backgroundColor: const Color(0xFFE2E8F0),
                            valueColor:
                                const AlwaysStoppedAnimation<Color>(_starGold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 28,
                        child: Text(
                          '$count',
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class InteractiveStarRatingComposer extends StatefulWidget {
  const InteractiveStarRatingComposer({
    super.key,
    required this.eligibility,
    required this.onSubmit,
    this.onSignInRequested,
  });

  final ProductRatingEligibility eligibility;
  final Future<void> Function(int rating, String? reviewText) onSubmit;
  final VoidCallback? onSignInRequested;

  @override
  State<InteractiveStarRatingComposer> createState() =>
      _InteractiveStarRatingComposerState();
}

class _InteractiveStarRatingComposerState
    extends State<InteractiveStarRatingComposer> {
  static const _starLabels = {
    1: '1 — Terrible',
    2: '2 — Poor',
    3: '3 — Average',
    4: '4 — Good',
    5: '5 — Great',
  };

  late int _selectedRating;
  late final TextEditingController _reviewCtrl;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.eligibility.myRating;
    _selectedRating = existing?.rating ?? 0;
    _reviewCtrl = TextEditingController(text: existing?.reviewText ?? '');
  }

  @override
  void didUpdateWidget(covariant InteractiveStarRatingComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMine = oldWidget.eligibility.myRating;
    final newMine = widget.eligibility.myRating;
    if (oldMine?.id != newMine?.id || oldMine?.rating != newMine?.rating) {
      if (newMine != null) {
        _selectedRating = newMine.rating;
        _reviewCtrl.text = newMine.reviewText ?? '';
      }
    }
  }

  @override
  void dispose() {
    _reviewCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (_selectedRating < 1 || _selectedRating > 5) {
      setState(() => _error = 'Please tap a star from 1 to 5.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_selectedRating, _reviewCtrl.text);
    } catch (e) {
      if (mounted) {
        setState(() => _error = Formatters.extractError(e));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final elig = widget.eligibility;

    if (!elig.authenticated) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.canvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.rate_review_outlined, color: AppTheme.muted),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Sign in after purchasing this item to leave a verified star rating.',
                style: TextStyle(fontSize: 13, color: AppTheme.ink),
              ),
            ),
            if (widget.onSignInRequested != null)
              TextButton(
                onPressed: widget.onSignInRequested,
                child: const Text('Sign In'),
              ),
          ],
        ),
      );
    }

    if (!elig.canRate) {
      final msg = elig.isOwnProduct
          ? 'Suppliers cannot submit ratings on their own products.'
          : 'Verified Purchase Only — Purchase and pay for (or receive) this product to rate it.';
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.canvas,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_outlined, color: AppTheme.muted, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(fontSize: 13, color: AppTheme.muted),
              ),
            ),
          ],
        ),
      );
    }

    final isUpdating = elig.myRating != null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isUpdating ? 'Update Your Rating' : 'Rate This Product',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Verified Purchase',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF166534),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              ...List.generate(5, (idx) {
                final starValue = idx + 1;
                final filled = starValue <= _selectedRating;
                return IconButton(
                  tooltip: 'Rate $starValue ${starValue == 1 ? 'star' : 'stars'}',
                  onPressed: _submitting
                      ? null
                      : () => setState(() {
                            _selectedRating = starValue;
                            _error = null;
                          }),
                  icon: Icon(
                    filled ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: filled ? _starGold : _starEmpty,
                    size: 32,
                  ),
                );
              }),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _starLabels[_selectedRating] ?? 'Tap a star',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _reviewCtrl,
            enabled: !_submitting,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'Written review (optional)',
              hintText: 'What did you like or dislike about this product?',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: const TextStyle(
                color: Color(0xFFDC2626),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _submitting ? null : _handleSubmit,
            icon: _submitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.star_rounded),
            label: Text(
              _submitting
                  ? 'Saving...'
                  : isUpdating
                      ? 'Update Rating'
                      : 'Submit Rating',
            ),
          ),
        ],
      ),
    );
  }
}

class ProductReviewTile extends StatelessWidget {
  const ProductReviewTile({super.key, required this.review});

  final ProductRatingModel review;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      review.reviewerName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppTheme.ink,
                      ),
                    ),
                    if (review.isVerifiedPurchase)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Verified Purchase',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (review.createdAt != null)
                Text(
                  Formatters.dateTime(review.createdAt!),
                  style: const TextStyle(fontSize: 11.5, color: AppTheme.muted),
                ),
            ],
          ),
          const SizedBox(height: 6),
          StarRatingDisplay(
            rating: review.rating.toDouble(),
            starSize: 15,
            showNumeric: false,
          ),
          if (review.reviewText != null &&
              review.reviewText!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              review.reviewText!,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF334155),
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

