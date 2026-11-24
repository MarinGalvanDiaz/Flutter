import 'package:material_ui/material_ui.dart';

/// Lightweight 60fps skeleton placeholder shown while tickets load (RNF1).
class SkeletonLoader extends StatelessWidget {
  /// Creates a [SkeletonLoader] with [itemCount] placeholder cards.
  const SkeletonLoader({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _bar(width: 110, height: 20),
                    _bar(width: 90, height: 20),
                  ],
                ),
                const SizedBox(height: 14),
                _bar(width: 220, height: 18),
                const SizedBox(height: 8),
                _bar(width: double.infinity, height: 14),
                const SizedBox(height: 6),
                _bar(width: 180, height: 14),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _bar({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
