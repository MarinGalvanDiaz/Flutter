import 'package:material_ui/material_ui.dart';

/// Marcador de posición tipo esqueleto ligero a 60 fps mostrado mientras cargan los tickets (RNF1).
class SkeletonLoader extends StatelessWidget {
  /// Crea un [SkeletonLoader] con [itemCount] tarjetas de carga simuladas.
  const SkeletonLoader({super.key, this.itemCount = 3});

  /// Cantidad de tarjetas de esqueleto que se renderizan en la lista.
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

  /// Construye una barra rectangular redondeada para simular una línea de texto o insignia.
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
