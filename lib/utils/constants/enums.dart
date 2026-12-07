enum AppRole { admin, user }

enum Role {
  admin,
  manager,
  operator,
  fleetOwner,
  fleetManager,
  fleetOperator,
  driver,
  user,
  unknown,
}

enum ChatType { support }

enum ChatMessageStatus { sending, sent, delivered, read, failed }

// Giữ nguyên enum cũ để không phá các switch và màn hình hiện tại.
enum OrderStatus { processing, shipped, cancelled, delivered, pending, paid, confirmed }

// Trạng thái xử lý đơn hàng do Seller/hệ thống quản lý.
enum OrderProcessingStatus { pending, confirmed, processing, readyForPickup, cancelled, completed }

// Trạng thái vận chuyển do Shipper quản lý.
enum ShippingStatus {
  awaitingPickup,
  pickedUp,
  inTransit,
  outForDelivery,
  delivered,
  deliveryFailed,
  customerRefused,
  returning,
  returned,
}

// Trạng thái thanh toán.
enum PaymentStatus { unpaid, paid, refundPending, refunded }

// Trạng thái yêu cầu trả hàng.
enum ReturnStatus {
  none,
  requested,
  approved,
  rejected,
  pickupPending,
  inTransit,
  received,
  completed,
}

enum TextSizes { small, medium, large }

enum ProductType { single, variable }
