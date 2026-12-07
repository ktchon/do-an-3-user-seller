class ShopStatisticsModel {
  final double rating;
  final int reviewCount;
  final int productCount;
  final double? responseRate;

  const ShopStatisticsModel({
    this.rating = 0,
    this.reviewCount = 0,
    this.productCount = 0,
    this.responseRate,
  });

  String get formattedRating => rating.toStringAsFixed(1);

  String get formattedResponseRate {
    if (responseRate == null) return '--';

    return '${responseRate!.toStringAsFixed(0)}%';
  }
}
