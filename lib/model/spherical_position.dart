// spherical_position.dart
class SphericalPosition {
  final int row;
  final int index;
  final int totalInRow;
  final double horizontalAngle;
  final double verticalAngle;
  final String label;

  SphericalPosition({
    required this.row,
    required this.index,
    required this.totalInRow,
    required this.horizontalAngle,
    required this.verticalAngle,
    required this.label,
  });

  static List<SphericalPosition> generatePositions() {
    List<SphericalPosition> positions = [];
    
    // Row 0: Top (1 photo) - looking up 60°
    positions.add(SphericalPosition(
      row: 0,
      index: 0,
      totalInRow: 1,
      horizontalAngle: 0,
      verticalAngle: 60,
      label: 'Top',
    ));

    // Row 1: Upper middle (9 photos) - 30° up
    for (int i = 0; i < 9; i++) {
      positions.add(SphericalPosition(
        row: 1,
        index: i,
        totalInRow: 9,
        horizontalAngle: i * 40.0,
        verticalAngle: 30,
        label: 'Upper ${i + 1}/9',
      ));
    }

    // Row 2: Middle (13 photos) - 0° (horizon)
    for (int i = 0; i < 13; i++) {
      positions.add(SphericalPosition(
        row: 2,
        index: i,
        totalInRow: 13,
        horizontalAngle: i * 27.7, // 360/13 ≈ 27.7
        verticalAngle: 0,
        label: 'Middle ${i + 1}/13',
      ));
    }

    // Row 3: Lower middle (9 photos) - 30° down
    for (int i = 0; i < 9; i++) {
      positions.add(SphericalPosition(
        row: 3,
        index: i,
        totalInRow: 9,
        horizontalAngle: i * 40.0,
        verticalAngle: -30,
        label: 'Lower ${i + 1}/9',
      ));
    }

    // Row 4: Bottom (1 photo) - looking down 60°
    positions.add(SphericalPosition(
      row: 4,
      index: 0,
      totalInRow: 1,
      horizontalAngle: 0,
      verticalAngle: -60,
      label: 'Bottom',
    ));

    return positions;
  }
}