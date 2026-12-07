const functions = require("firebase-functions");
const admin = require("firebase-admin");
const { onDocumentCreated, onDocumentUpdated, onDocumentWritten} = require("firebase-functions/v2/firestore");

admin.initializeApp();

const db = admin.firestore();
const axios = require("axios");

const GHN_TOKEN = "1f1b3a6d-33c4-11f1-a973-aee5264794df";
const GHN_SHOP_ID = "199906"; 

function mapStatus(status) {
  switch (status) {
    case "ready_to_pick": return "Chờ lấy hàng";
    case "picking": return "Đang lấy hàng";
    case "picked": return "Đã lấy hàng";
    case "transporting": return "Đang vận chuyển";
    case "delivering": return "Đang giao hàng";
    case "delivered": return "Đã giao";
    case "cancel": return "Đã huỷ";
    default: return status;
  }
}
// 1. Webhook Sepay
exports.sepayWebhook = functions.https.onRequest(async (req, res) => {
  if (req.method !== 'POST') {
    return res.status(405).send('Method Not Allowed');
  }

  try {
    const data = req.body || {};
    console.log("Webhook nhận được đầy đủ:", JSON.stringify(data));

    const amount = Number(data.amount || data.transferAmount || 0);
    let orderId = (data.description || data.content || data.transaction_content || "").trim();

    const match = orderId.match(/(ORDER\d+)/i);
    if (match) orderId = match[1];

    if (amount <= 0 || !orderId) {
      console.log("Thiếu amount hoặc orderId", { amount, orderId });
      return res.status(400).send("Thiếu amount hoặc orderId");
    }

    console.log("Parsed: OrderId =", orderId, "| Amount =", amount);

    // Bước 1: Tìm mapping từ orderId để lấy userId
    const mappingRef = db.collection("OrderIds").doc(orderId);
    const mappingDoc = await mappingRef.get();

    if (!mappingDoc.exists) {
      console.log("Không tìm thấy mapping cho order:", orderId);
      return res.status(200).send("Order mapping not found");
    }

    const mappingData = mappingDoc.data();
    const userId = mappingData.userId;

    if (!userId) {
      console.log("Mapping thiếu userId cho order:", orderId);
      return res.status(200).send("Invalid mapping");
    }

    // Bước 2: Lấy document order thực tế
    const orderRef = db.collection("Users").doc(userId).collection("Orders").doc(orderId);
    const orderDoc = await orderRef.get();

    if (!orderDoc.exists) {
      console.log("Không tìm thấy order thực tế:", orderId);
      return res.status(200).send("Order not found");
    }

    const orderData = orderDoc.data();
    const orderAmount = Number(orderData.totalAmount || 0);

    if (Math.abs(amount - orderAmount) > 1000) {
      console.log("Số tiền không khớp", { order: orderAmount, received: amount });
      return res.status(200).send("Amount mismatch");
    }

    if (orderData.status === "paid" || orderData.paymentVerified === true) {
      console.log("Đã xử lý trước đó:", orderId);
      return res.status(200).send("Already processed");
    }

    // Update order
    await orderRef.update({
      status: "paid",
      paymentVerified: true,
      paidAt: admin.firestore.FieldValue.serverTimestamp(),
      paymentMethod: "bank_transfer",
    });

    console.log("🎉 Thành công: Paid order", orderId, "User:", userId);
    return res.status(200).send("OK");

  } catch (error) {
    console.error("Lỗi webhook:", error.stack || error.message);
    return res.status(500).send("Internal Server Error: " + (error.message || 'Unknown error'));
  }
}
);
// 2. Tự động huỷ đơn hàng pending sau expireAt (trigger khi tạo order)
exports.autoCancelExpiredOrders = onDocumentCreated(
  'Users/{userId}/Orders/{orderId}',
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data();

    // Chỉ xử lý nếu là pending và có expireAt
    if (data.status !== 'pending' || !data.expireAt) {
      return;
    }

    const createdAt = data.createdAt?.toDate();
      if (!createdAt) return;

      const expireAt = new Date(createdAt.getTime() + 60 * 1000); // 1 phút
      const now = new Date();
      const delayMs = expireAt.getTime() - now.getTime();

    if (delayMs <= 0) {
      // Đã hết hạn ngay khi tạo
      await snap.ref.update({
        status: 'cancelled',
        cancelReason: 'Hết thời gian thanh toán',
        cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      // await db.collection('OrderIds').doc(event.params.orderId).delete();

      console.log(`Đơn hàng ${event.params.orderId} đã huỷ ngay khi tạo (hết hạn)`);
      return;
    }

    // Lên lịch huỷ (setTimeout)
    setTimeout(async () => {
      try {
        const currentSnap = await snap.ref.get();
        if (currentSnap.exists && currentSnap.data().status === 'pending') {
          await snap.ref.update({
            status: 'cancelled',
            cancelReason: 'Hết thời gian thanh toán (server)',
            cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
          });

          // await db.collection('OrderIds').doc(event.params.orderId).delete();

          console.log(`Đơn hàng ${event.params.orderId} đã tự động huỷ do hết hạn`);
        }
      } catch (err) {
        console.error("Lỗi khi huỷ đơn hết hạn:", err);
      }
    }, delayMs);
  }
);

exports.syncGHNOrder = functions.https.onRequest(async (req, res) => {
  try {
    const { order_code, userId, orderId } = req.body;

    if (!order_code || !userId || !orderId) {
      return res.status(400).send("Missing order_code, userId, or orderId");
    }

    // ================= FAKE TIMELINE TỪ HCM → CẦN THƠ =================
    const now = Date.now();  

    const fakeTimeline = [
      {
        status: "delivered",
        title: "Đã giao hàng thành công",
        time: new Date(now - 10 * 60 * 1000),
      },
      {
        status: "delivering",
        title: "Đang giao hàng tại Cần Thơ",
        time: new Date(now - 30 * 60 * 1000),
      },
      {
        status: "sorting",
        title: "Đang trung chuyển tại kho Cần Thơ",
        time: new Date(now - 2 * 60 * 60 * 1000),
      },
      {
        status: "transporting",
        title: "Đang vận chuyển từ TP.HCM",
        time: new Date(now - 5 * 60 * 60 * 1000),
      },
      {
        status: "picked",
        title: "Đã lấy hàng",
        time: new Date(now - 7 * 60 * 60 * 1000),
      },
      {
        status: "ready_to_pick",
        title: "Chờ lấy hàng",
        time: new Date(now - 10 * 60 * 60 * 1000),
      },
    ];

    const lastStatus = "delivered";  

    const orderRef = db
      .collection("Users").doc(userId)
      .collection("Orders").doc(orderId);

    await orderRef.update({
      timeline: fakeTimeline,
      ghnStatus: lastStatus,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    console.log(`✅ Fake timeline HCM → Cần Thơ cho order ${orderId}`);

    return res.json({
      success: true,
      ghnStatus: lastStatus,
      timeline: fakeTimeline,
    });

  } catch (error) {
    console.error("❌ syncGHNOrder error:", error);
    return res.status(500).send(error.toString());
  }
});
exports.createGHNOrder = functions.https.onRequest(async (req, res) => {
  try {
    const { orderId, userId } = req.body;

    const orderRef = db.collection("Users").doc(userId).collection("Orders").doc(orderId);
    const orderDoc = await orderRef.get();

    if (!orderDoc.exists) {
      return res.status(404).send("Order not found");
    }

    const order = orderDoc.data();

    /// TRÁNH TẠO 2 LẦN
    if (order.ghnCode) {
      return res.json({ ghnOrderCode: order.ghnCode });
    }

    /// CALL GHN CREATE
    const ghnRes = await axios.post(
      "https://dev-online-gateway.ghn.vn/shiip/public-api/v2/shipping-order/create",
      {
        payment_type_id: 2,
        note: "Shop App Order",
        required_note: "KHONGCHOXEMHANG",

        /// FROM (shop)
        from_name: "Shop App",
        from_phone: "0900000000",
        from_address: "Cần Thơ",
        from_district_id: 1493,
        from_ward_code: "1A0710",

        /// TO (user)
        to_name: order.address?.Name || "Khách",
        to_phone: order.address?.PhoneNumber || "0000000000",
        to_address: order.address?.Street || "",

        to_district_id: order.address?.districtId || 1493,  
        to_ward_code: order.address?.wardCode || "1A0710",  

        cod_amount: Math.round(order.totalAmount || 0),

        weight: 200,
        length: 10,
        width: 10,
        height: 10,

        service_type_id: 2,

        items: order.items.map(i => ({
          name: i.title,
          quantity: i.quantity,
          weight: 200,
        })),
      },
      {
        headers: {
          Token: GHN_TOKEN,
          ShopId: GHN_SHOP_ID,
          "Content-Type": "application/json",
        },
      }
    );

    const ghnOrderCode = ghnRes.data.data.order_code;

    /// SAVE GHN CODE
    await orderRef.update({
      ghnCode: ghnOrderCode,
      shippingProvider: "GHN",
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    console.log("🚚 GHN order created:", ghnOrderCode);

    return res.json({ ghnOrderCode });

  } catch (e) {
    console.error("❌ GHN create error:", e.response?.data || e.message);
    return res.status(500).send(e.toString());
  }
});
// ════════════════════════════════════════════════════════════
// HELPER: Gửi FCM + lưu Notification document
// ════════════════════════════════════════════════════════════
  
  async function sendNotification({
    userId,
    type,
    subtype,
    title,
    body,
    image,
    data,
    notificationId,
  }) {
    const userDoc = await db.collection("Users").doc(userId).get();

    if (!userDoc.exists) {
      console.warn(`[Notification] User not found: ${userId}`);
      return;
    }

    const fcmToken = userDoc.data()?.fcmToken || null;

    const notificationRef = notificationId
      ? db.collection("Notifications").doc(notificationId)
      : db.collection("Notifications").doc();

    // Tạo notification nếu chưa tồn tại.
    // Nếu đã tồn tại nhưng FCM chưa gửi thành công, cho phép retry.
    const shouldSendPush = await db.runTransaction(async (transaction) => {
      const existing = await transaction.get(notificationRef);

      if (existing.exists) {
        const status = existing.data()?.pushStatus;

        // Đã gửi thành công thì không gửi lại.
        if (status === "SENT") return false;

        // Không có token thì giữ thông báo trong ứng dụng,
        // không cố gửi push.
        if (!fcmToken) {
          transaction.update(notificationRef, {
            pushStatus: "NO_TOKEN",
          });
          return false;
        }

        transaction.update(notificationRef, {
          pushStatus: "SENDING",
          pushAttemptAt: admin.firestore.FieldValue.serverTimestamp(),
          pushError: admin.firestore.FieldValue.delete(),
        });

        return true;
      }

      transaction.create(notificationRef, {
        userId,
        type,
        subtype: subtype || null,
        title,
        body,
        image: image || null,
        isRead: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        data: data || {},
        pushStatus: fcmToken ? "SENDING" : "NO_TOKEN",
        pushAttemptAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return Boolean(fcmToken);
    });

    if (!shouldSendPush) {
      if (!fcmToken) {
        console.warn(`[Notification] User has no FCM token: ${userId}`);
      }
      return;
    }

    const payloadData = Object.fromEntries(
      Object.entries({
        ...(data || {}),
        type,
        subtype: subtype || "",
        notificationId: notificationRef.id,
        recipientRole: "CUSTOMER",
      }).map(([key, value]) => [
        key,
        String(value ?? ""),
      ])
    );

    try {
      await admin.messaging().send({
        token: fcmToken,
        notification: { title, body },
        data: payloadData,
        android: {
          notification: {
            channelId:
              type === "order"
                ? "order_channel"
                : type === "chat"
                  ? "chat_channel"
                  : type === "promo"
                    ? "promo_channel"
                    : "general_channel",
          },
          priority: "high",
        },
        apns: {
          payload: {
            aps: {
              badge: 1,
              sound: "default",
            },
          },
        },
      });

      await notificationRef.update({
        pushStatus: "SENT",
        pushSentAt: admin.firestore.FieldValue.serverTimestamp(),
        pushError: admin.firestore.FieldValue.delete(),
      });

      console.log(`[FCM] Sent to ${userId}: ${title}`);
    } catch (error) {
      await notificationRef.update({
        pushStatus: "FAILED",
        pushError: String(error?.message || error).slice(0, 500),
      });

      // Bắt buộc ném lỗi để Cloud Functions retry.
      throw error;
    }
  }


// ════════════════════════════════════════════════════════════
// SELLER NOTIFICATIONS
// Dùng riêng helper này để giữ nguyên luồng thông báo Customer.
// ════════════════════════════════════════════════════════════

async function getShopOwnerId(shopId) {
  const normalizedShopId = String(shopId || "").trim();
  if (!normalizedShopId) return null;

  const shopSnap = await db.collection("Shops").doc(normalizedShopId).get();

  if (!shopSnap.exists) {
    console.warn(`[SellerNotification] Shop not found: ${normalizedShopId}`);
    return null;
  }

  const ownerId = String(shopSnap.data()?.ownerId || "").trim();
  return ownerId || null;
}

function stringifyFcmData(value) {
  if (value === null || value === undefined) return "";
  if (typeof value === "string") return value;

  if (typeof value === "number" || typeof value === "boolean") {
    return String(value);
  }

  return JSON.stringify(value);
}

async function sendSellerNotification({
  sellerId,
  type,
  subtype,
  title,
  body,
  image,
  data,
  notificationId,
}) {
  if (!sellerId || !notificationId) {
    throw new Error("sendSellerNotification: thiếu sellerId hoặc notificationId.");
  }

  const userRef = db.collection("Users").doc(sellerId);
  const userSnap = await userRef.get();

  if (!userSnap.exists) {
    console.warn(`[SellerNotification] Seller user not found: ${sellerId}`);
    return;
  }

  const fcmToken = userSnap.data()?.fcmToken || null;
  const notificationRef = db.collection("Notifications").doc(notificationId);

  // Claim gửi FCM trong transaction để hạn chế gửi trùng.
  const shouldSendPush = await db.runTransaction(async (transaction) => {
    const existing = await transaction.get(notificationRef);

    if (existing.exists) {
      const current = existing.data() || {};

      if (
        current.pushStatus === "SENT" ||
        current.pushStatus === "NO_TOKEN" ||
        current.pushSentAt
      ) {
        return false;
      }

      const lastAttemptAt = current.pushAttemptAt?.toDate?.();

      const isRecentAttempt =
        current.pushStatus === "SENDING" &&
        lastAttemptAt &&
        Date.now() - lastAttemptAt.getTime() < 2 * 60 * 1000;

      if (isRecentAttempt) return false;

      transaction.update(notificationRef, {
        pushStatus: fcmToken ? "SENDING" : "NO_TOKEN",
        pushAttemptAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return Boolean(fcmToken);
    }

    transaction.create(notificationRef, {
      userId: sellerId,
      type,
      subtype: subtype || null,
      title,
      body,
      image: image || null,
      isRead: false,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      data: {
        ...(data || {}),
        recipientRole: "SELLER",
      },
      pushStatus: fcmToken ? "SENDING" : "NO_TOKEN",
      pushAttemptAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return Boolean(fcmToken);
  });

  if (!shouldSendPush) {
    if (!fcmToken) {
      console.warn(`[SellerNotification] Seller has no FCM token: ${sellerId}`);
    }
    return;
  }

  const payloadData = Object.fromEntries(
    Object.entries({
      ...(data || {}),
      type,
      subtype: subtype || "",
      recipientRole: "SELLER",
      notificationId,
    }).map(([key, value]) => [key, stringifyFcmData(value)])
  );

  try {
    await admin.messaging().send({
      token: fcmToken,
      notification: { title, body },
      data: payloadData,
      android: {
        priority: "high",
        notification: {
          channelId: type === "order" ? "order_channel" : "general_channel",
        },
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
            badge: 1,
          },
        },
      },
    });

    await notificationRef.update({
      pushStatus: "SENT",
      pushSentAt: admin.firestore.FieldValue.serverTimestamp(),
      pushError: admin.firestore.FieldValue.delete(),
    });

    console.log(`[SellerNotification] FCM sent to ${sellerId}: ${title}`);
  } catch (error) {
    await notificationRef.update({
      pushStatus: "PENDING",
      pushError: String(error?.message || error).slice(0, 500),
    });

    // Ném lỗi để Cloud Functions retry.
    throw error;
  }
}


// 1. Khách hàng theo dõi Shop.
exports.onSellerNewFollower = onDocumentCreated(
  {
    document: "Shops/{shopId}/Followers/{customerId}",
    retry: true,
  },
  async (event) => {
    const { shopId, customerId } = event.params;

    const sellerId = await getShopOwnerId(shopId);

    if (!sellerId || sellerId === customerId) return;

    await sendSellerNotification({
      sellerId,
      type: "follower",
      subtype: "new_follower",
      title: "Cửa hàng có người theo dõi mới",
      body: "Một khách hàng vừa theo dõi cửa hàng của bạn.",
      data: {
        shopId,
        customerId,
        recipientRole: "SELLER",
      },
      notificationId:
        `seller_follower_${shopId}_${customerId}_${event.id}`,
    });
  }
);


// 2. Khách hàng đặt đơn hàng thuộc Shop.
exports.onSellerNewOrder = onDocumentCreated(
  {
    document: "Orders/{orderId}",
    retry: true,
  },
  async (event) => {
    const order = event.data?.data();
    if (!order) return;

    const { orderId } = event.params;

    const shopId = String(order.shopId || "").trim();
    const customerId = String(order.userId || "").trim();

    if (!shopId) {
      console.warn(`[SellerNotification] Order ${orderId} thiếu shopId.`);
      return;
    }

    const sellerId = await getShopOwnerId(shopId);

    if (!sellerId || sellerId === customerId) return;

    const items = Array.isArray(order.items) ? order.items : [];
    const firstItem = items[0] || {};

    const productName = firstItem.title || firstItem.name || "sản phẩm";

    const itemSummary = items.length > 1
      ? `${productName} và ${items.length - 1} sản phẩm khác`
      : productName;

    await sendSellerNotification({
      sellerId,
      type: "order",
      subtype: "new_order",
      title: "Bạn có đơn hàng mới",
      body: `Đơn hàng ${orderId} vừa được tạo • ${itemSummary}`,
      image: firstItem.image || firstItem.thumbnail || null,
      data: {
        orderId,
        shopId,
        recipientRole: "SELLER",
      },
      notificationId: `seller_order_${orderId}`,
    });
  }
);


// 3. Admin duyệt hoặc từ chối sản phẩm.
exports.onSellerProductModerated = onDocumentUpdated(
  {
    document: "Products/{productId}",
    retry: true,
  },
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();

    if (!before || !after) return;

    const oldStatus = String(before.approvalStatus || "").toUpperCase();
    const newStatus = String(after.approvalStatus || "").toUpperCase();

    if (oldStatus === newStatus) return;

    if (newStatus !== "APPROVED" && newStatus !== "REJECTED") {
      return;
    }

    const { productId } = event.params;

    const shopId = String(after.shopId || "").trim();

    if (!shopId) {
      console.warn(`[SellerNotification] Product ${productId} thiếu shopId.`);
      return;
    }

    const sellerId = await getShopOwnerId(shopId);
    if (!sellerId) return;

    const productName = after.title || after.name || "Sản phẩm";

    const isApproved = newStatus === "APPROVED";

    const rejectionReason = String(after.rejectionReason || "").trim();

    await sendSellerNotification({
      sellerId,
      type: "product",
      subtype: isApproved ? "approved" : "rejected",

      title: isApproved
        ? "Sản phẩm đã được duyệt"
        : "Sản phẩm chưa được duyệt",

      body: isApproved
        ? `"${productName}" đã được duyệt và có thể hiển thị trên cửa hàng.`
        : `"${productName}" đã bị từ chối.${rejectionReason ? ` Lý do: ${rejectionReason}` : ""}`,

      image: after.thumbnail || after.image || null,

      data: {
        productId,
        shopId,
        approvalStatus: newStatus,
        recipientRole: "SELLER",
      },

      notificationId:
        `seller_product_${productId}_${newStatus}_${event.id}`,
    });
  }
);

function resolveOrderNotification(before, after) {
  const wasPaid =
  before?.paymentStatus === "paid" ||
  before?.status === "paid";

  const isPaid =
  after?.paymentStatus === "paid" ||
  after?.status === "paid";

  const oldShippingStatus = before?.shippingStatus || "";
  const newShippingStatus = after?.shippingStatus || "";

  

  const oldPaymentStatus = before?.paymentStatus || before?.status || "";
  const newPaymentStatus = after?.paymentStatus || after?.status || "";

  const oldOrderStatus = before?.orderStatus || "";
  const newOrderStatus = after?.orderStatus || "";

  // Đơn mới được tạo.
  if (!before) {
    if (newPaymentStatus === "paid") {
      return {
        eventKey: "paid",
        subtype: "confirmed",
        title: "Thanh toán thành công",
        body: "Đơn hàng của bạn đã được thanh toán thành công.",
      };
    }

    return {
      eventKey: "placed",
      subtype: "placed",
      title: "Đặt hàng thành công",
      body: "Đơn hàng của bạn đã được tạo thành công.",
    };
  }

  // Thanh toán thành công.
  if (!wasPaid && isPaid) {
    return {
      eventKey: "paid",
      subtype: "confirmed",
      title: "Thanh toán thành công",
      body: "Shop sẽ sớm chuẩn bị đơn hàng của bạn.",
    };
  }

  // Trạng thái xử lý của Shop.
  if (oldOrderStatus !== newOrderStatus) {
    switch (newOrderStatus) {
      case "confirmed":
        return {
          eventKey: "confirmed",
          subtype: "confirmed",
          title: "Shop đã xác nhận đơn hàng",
          body: "Shop đã tiếp nhận và xác nhận đơn hàng của bạn.",
        };

      case "processing":
        return {
          eventKey: "processing",
          subtype: "packed",
          title: "Shop đang chuẩn bị hàng",
          body: "Đơn hàng của bạn đang được chuẩn bị.",
        };

      case "readyForPickup":
        return {
          eventKey: "ready_for_pickup",
          subtype: "packed",
          title: "Đơn hàng đã sẵn sàng",
          body: "Đơn hàng đã sẵn sàng để bàn giao cho đơn vị vận chuyển.",
        };

      case "cancelled":
        return {
          eventKey: "cancelled",
          subtype: "failed",
          title: "Đơn hàng đã bị hủy",
          body: after.cancelReason || "Đơn hàng của bạn đã bị hủy.",
        };
    }
  }

  // Trạng thái vận chuyển của Shipper.
  if (oldShippingStatus !== newShippingStatus) {
    switch (newShippingStatus) {
      case "pickedUp":
        return {
          eventKey: "picked_up",
          subtype: "shipping",
          title: "Đơn hàng đã được lấy",
          body: "Đơn hàng đã được bàn giao cho đơn vị vận chuyển.",
        };

      case "inTransit":
        return {
          eventKey: "in_transit",
          subtype: "shipping",
          title: "Đơn hàng đang vận chuyển",
          body: "Đơn hàng đang trên đường đến bạn.",
        };

      case "outForDelivery":
        return {
          eventKey: "out_for_delivery",
          subtype: "shipping",
          title: "Shipper đang giao hàng",
          body: "Đơn hàng đang được giao đến địa chỉ của bạn.",
        };

      case "delivered":
        return {
          eventKey: "delivered",
          subtype: "delivered",
          title: "Giao hàng thành công",
          body: "Bạn đã nhận được đơn hàng. Hãy đánh giá sản phẩm nhé!",
        };

      case "deliveryFailed":
        return {
          eventKey: "delivery_failed",
          subtype: "failed",
          title: "Giao hàng không thành công",
          body: after.deliveryFailureReason ||
            "Shipper chưa thể giao đơn hàng cho bạn.",
        };

      case "customerRefused":
        return {
          eventKey: "customer_refused",
          subtype: "failed",
          title: "Đơn hàng bị từ chối nhận",
          body: after.refusalReason ||
            "Đơn hàng đang chờ xử lý hoàn trả về Shop.",
        };

      case "returning":
        return {
          eventKey: "returning",
          subtype: "returned",
          title: "Đơn hàng đang được hoàn về Shop",
          body: "Đơn hàng đang trên đường hoàn trả về Shop.",
        };

      case "returned":
        return {
          eventKey: "returned",
          subtype: "returned",
          title: "Đơn hàng đã hoàn về Shop",
          body: "Shop đã nhận lại đơn hàng của bạn.",
        };
    }
  }

  return null;
}
 
// ════════════════════════════════════════════════════════════
// 5. NOTIFICATION: Đơn hàng đổi trạng thái
// ════════════════════════════════════════════════════════════
 
async function handleOrderNotification(event, orderType) {
  const beforeSnapshot = event.data?.before;
  const afterSnapshot = event.data?.after;

  if (!afterSnapshot?.exists) return;

  const before = beforeSnapshot?.exists
    ? beforeSnapshot.data()
    : null;

  const after = afterSnapshot.data();

  const userId = after.userId;
  const orderId = event.params.orderId;

  if (!userId || !orderId) return;

  const notification = resolveOrderNotification(before, after);

  if (!notification) return;

  const items = Array.isArray(after.items) ? after.items : [];
  const firstItem = items[0] || {};

  const productName =
    firstItem.title || firstItem.name || "sản phẩm";

  const itemText = items.length > 1
    ? `${productName} và ${items.length - 1} sản phẩm khác`
    : productName;

  const shopId = after.shopId || "";
  const parentOrderId = after.parentOrderId ||
    after.checkoutGroupId || "";

  const data = {
    orderId,
    shopId,
    parentOrderId,
    orderType,
  };

  // Không để thông báo của các đơn Shop bị nhầm lẫn.
  const body = `${orderId} • ${notification.body} • ${itemText}`;

  await sendNotification({
    userId,
    type: "order",
    subtype: notification.subtype,
    title: notification.title,
    body,
    image: firstItem.image || firstItem.thumbnail || null,
    data,
    notificationId: `order_${orderId}_${notification.eventKey}`,
  });

  // Đơn QR tổng được giữ để đối soát thanh toán.
  // Khi đã tách ShopOrders, thông báo trạng thái giao hàng
  // sẽ được phát sinh từ từng đơn con.
  if (
    orderType === "Legacy" &&
    Array.isArray(after.items) &&
    after.items.length > 0 &&
    after.paymentMethod === "bank_transfer" &&
    notification.eventKey !== "paid"
  ) {
    return;
  }
}

exports.onCanonicalOrderWritten = onDocumentWritten(
  "Orders/{orderId}",
  async (event) => {
    await handleOrderNotification(event, "Orders");
  }
);

exports.onShopOrderWritten = onDocumentWritten(
  "ShopOrders/{orderId}",
  async (event) => {
    await handleOrderNotification(event, "ShopOrders");
  }
);

exports.onLegacyOrderWritten = onDocumentWritten(
  "Users/{userId}/Orders/{orderId}",
  async (event) => {
    await handleOrderNotification(event, "Legacy");
  }
);
 
// ════════════════════════════════════════════════════════════
// 6. NOTIFICATION: Nhắc đánh giá sau khi giao hàng
// ════════════════════════════════════════════════════════════
 
exports.onOrderDelivered = onDocumentUpdated(
  "Users/{userId}/Orders/{orderId}",
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const { userId, orderId } = event.params;
 
    if (before.status === "delivered" || after.status !== "delivered") return;
 
    const items = after.items || [];
    await sendNotification({
      userId,
      type: "review",
      subtype: "remind",
      title: "⭐ Đánh giá sản phẩm",
      body: "Bạn đã nhận được hàng. Hãy chia sẻ trải nghiệm của bạn nhé!",
      data: { orderId, productId: items[0]?.productId || "" },
    });
  }
);
 
// ════════════════════════════════════════════════════════════
// 7. NOTIFICATION: Coupon mới
// ════════════════════════════════════════════════════════════
 
exports.onNewCoupon = onDocumentCreated("Coupons/{couponId}", async (event) => {
  const coupon = event.data.data();
  const { couponId } = event.params;
  if (!coupon.isActive) return;

  // ── Đúng field name theo Firestore ──
  const code      = coupon.code  || '';
  const value     = coupon.value || 0;
  const type      = coupon.type  || '';          
  const minOrder  = coupon.minOrder  || 0;
  const maxDiscount = coupon.maxDiscount || 0;

  // Build nội dung body
  let discountText = '';
  if (type === 'percentage') {
    discountText = `Giảm ${value}% - Tối đa ${Number(maxDiscount).toLocaleString('vi-VN')}đ`;
  } else {
    discountText = `Giảm ${Number(value).toLocaleString('vi-VN')}đ`;
  }

  const minOrderText = minOrder > 0
    ? ` - Đơn tối thiểu ${Number(minOrder).toLocaleString('vi-VN')}đ`
    : '';

  const expiryDate = coupon.expiryDate?.toDate?.();
  const expiryText = expiryDate
    ? ` - HSD: ${expiryDate.toLocaleDateString('vi-VN')}`
    : '';

  const usersSnap = await db.collection("Users").get();
  await Promise.allSettled(
    usersSnap.docs.map((doc) =>
      sendNotification({
        userId: doc.id,
        type: "promo",
        subtype: "coupon",
        title: `🎟️ Mã giảm giá mới: ${code}`,
        body: discountText + minOrderText + expiryText,
        data: { couponId, code },
      })
    )
  );
});
 
// ════════════════════════════════════════════════════════════
// 8. NOTIFICATION: Banner mới
// ════════════════════════════════════════════════════════════
 
exports.onNewBanner = onDocumentCreated("Banners/{bannerId}", async (event) => {
  const banner = event.data.data();
  const { bannerId } = event.params;
  if (!banner.isActive) return;
 
  const usersSnap = await db.collection("Users").get();
  await Promise.allSettled(
    usersSnap.docs.map((doc) =>
      sendNotification({
        userId: doc.id,
        type: "promo",
        subtype: "banner",
        title: "🔥 " + (banner.title || "Ưu đãi mới từ Shop"),
        body: banner.description || "Khám phá ngay các sản phẩm đang giảm giá",
        image: banner.imageUrl || null,
        data: { bannerId },
      })
    )
  );
});
 
// ════════════════════════════════════════════════════════════
// 9. NOTIFICATION: Sản phẩm đã xem giảm giá
// ════════════════════════════════════════════════════════════
 
exports.onProductPriceChange = onDocumentUpdated(
  "Products/{productId}",
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const { productId } = event.params;
 
    const oldPrice = before.salePrice || before.price;
    const newPrice = after.salePrice || after.price;
 
    if (!newPrice || newPrice >= oldPrice) return;
 
    const discount = Math.round(((oldPrice - newPrice) / oldPrice) * 100);
    if (discount < 10) return;
 
    const searchSnap = await db
      .collectionGroup("SearchHistory")
      .where("viewedProducts", "array-contains", productId)
      .get();
 
    const notifiedUsers = new Set();
    const batch = [];
 
    for (const doc of searchSnap.docs) {
      const userId = doc.ref.parent.parent.id;
      if (notifiedUsers.has(userId)) continue;
      notifiedUsers.add(userId);
 
      batch.push(
        sendNotification({
          userId,
          type: "personal",
          subtype: "price_drop",
          title: `💰 Sản phẩm bạn xem giảm ${discount}%`,
          body: `"${after.title || after.name}" đang giảm còn ${newPrice.toLocaleString("vi-VN")}đ`,
          image: after.thumbnail || after.images?.[0] || null,
          data: { productId },
        })
      );
    }
 
    await Promise.allSettled(batch);
  }
);
 
// ════════════════════════════════════════════════════════════
// 10. NOTIFICATION: Review được duyệt
// ════════════════════════════════════════════════════════════
 
exports.onReviewApproved = onDocumentUpdated(
  "Reviews/{reviewId}",
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const { reviewId } = event.params;
 
    if (before.status === "approved" || after.status !== "approved") return;
 
    await sendNotification({
      userId: after.userId,
      type: "review",
      subtype: "approved",
      title: "👍 Đánh giá của bạn đã được duyệt",
      body: "Cảm ơn bạn đã chia sẻ trải nghiệm. Đánh giá đã được hiển thị!",
      data: { reviewId, productId: after.productId },
    });
  }
);
 
// ════════════════════════════════════════════════════════════
// 11. NOTIFICATION: Tin nhắn chat mới
// ════════════════════════════════════════════════════════════
 
exports.onNewChatMessage = onDocumentCreated(
  "Chats/{chatId}/Messages/{messageId}",
  async (event) => {
    const message = event.data.data();
    const { chatId } = event.params;
 
    const chatDoc = await db.collection("Chats").doc(chatId).get();
    if (!chatDoc.exists) return;
 
    const chat = chatDoc.data();
    const senderId = message.senderId;
    const participants = chat.participants || [];
    const recipientId = participants.find((id) => id !== senderId);
    if (!recipientId) return;
 
    const senderDoc = await db.collection("Users").doc(senderId).get();
    const senderData = senderDoc.data() || {};
 
    await sendNotification({
      userId: recipientId,
      type: "chat",
      subtype: "message",
      title: senderData.name || "Shop",
      body: message.text || "Đã gửi một tệp đính kèm",
      image: senderData.avatar || null,
      data: { chatId, senderId },
    });
  }
);

  const {
    onConversationMessageNotificationCreated,
  } = require("./src/chat/on_conversation_message_notification_created");

  exports.onConversationMessageNotificationCreated =
    onConversationMessageNotificationCreated;

  const {
    onConversationMessageCreated,
    requestSeller,
    finishSellerHandling,
    pauseConversationAI,
    resumeConversationAI,
  } = require("./src/chat/on_conversation_message_created");

  exports.onConversationMessageCreated = onConversationMessageCreated;
  exports.requestSeller = requestSeller;
  exports.finishSellerHandling = finishSellerHandling;
  exports.pauseConversationAI = pauseConversationAI;
  exports.resumeConversationAI = resumeConversationAI;


  const {
    onConversationResponseMetricsCreated,
  } = require("./src/chat/on_conversation_response_metrics");

  exports.onConversationResponseMetricsCreated =
    onConversationResponseMetricsCreated;

  const {
    sendSellerAIMessage,
  } = require("./src/seller/seller_ai_callable");

  exports.sendSellerAIMessage = sendSellerAIMessage;

  const {
    sendCustomerAIMessage,
  } = require("./src/customer/customer_ai_callable");

  exports.sendCustomerAIMessage = sendCustomerAIMessage;

  /*
  * Chỉ gửi notification khi Shop tạo phản hồi lần đầu.
  * Việc chỉnh sửa phản hồi không tạo thêm thông báo liên tục.
  */
  exports.onSellerReviewReplyCreated = onDocumentUpdated(
    {
      document: "Reviews/{reviewId}",
      retry: true,
    },
    async (event) => {
      const before = event.data?.before.data();
      const after = event.data?.after.data();

      if (!before || !after) return;

      const oldReply = before.sellerReply || null;
      const newReply = after.sellerReply || null;

      // Chỉ xử lý lần đầu Shop phản hồi.
      if (oldReply || !newReply) return;

      const customerId = String(after.userId || "").trim();
      const reviewId = event.params.reviewId;
      const productId = String(after.productId || "").trim();
      const shopId = String(newReply.shopId || "").trim();
      const shopName = String(newReply.sellerName || "Shop").trim();

      if (!customerId || !reviewId || !productId || !shopId) return;

      await sendNotification({
        userId: customerId,
        type: "review",
        subtype: "seller_reply",
        title: `${shopName} đã phản hồi đánh giá của bạn`,
        body: String(newReply.comment || "Shop đã phản hồi đánh giá sản phẩm."),
        data: {
          reviewId,
          productId,
          shopId,
          target: "seller_reply",
        },
        notificationId: `review_reply_${reviewId}_${event.id}`,
      });
    }
  );
  // ════════════════════════════════════════════════════════════
  // SELLER: CUSTOMER TẠO ĐÁNH GIÁ MỚI
  // ════════════════════════════════════════════════════════════

  exports.onSellerNewReview = onDocumentCreated(
    {
      document: "Reviews/{reviewId}",
      retry: true,
    },
    async (event) => {
      const review = event.data?.data();
      if (!review) return;

      const { reviewId } = event.params;

      const productId = String(review.productId || "").trim();
      const customerId = String(review.userId || "").trim();

      if (!productId || !customerId) {
        console.warn(
          `[SellerReview] Review ${reviewId} thiếu productId hoặc userId.`
        );
        return;
      }

      // Ưu tiên shopId đã được Customer ghi khi tạo Review.
      let shopId = String(review.shopId || "").trim();

      // Fallback cho trường hợp Review chưa có shopId.
      if (!shopId) {
        const productSnap = await db
          .collection("Products")
          .doc(productId)
          .get();

        if (!productSnap.exists) {
          console.warn(
            `[SellerReview] Không tìm thấy Product ${productId}.`
          );
          return;
        }

        const product = productSnap.data() || {};
        shopId = String(product.shopId || product.ShopId || "").trim();
      }

      if (!shopId) {
        console.warn(
          `[SellerReview] Không xác định được Shop của Product ${productId}.`
        );
        return;
      }

      const sellerId = await getShopOwnerId(shopId);

      if (!sellerId || sellerId === customerId) return;

      // Bổ sung metadata cho những Review được tạo từ luồng cũ.
      // Review mới từ Customer đã có sẵn hai trường này.
      const reviewRef = db.collection("Reviews").doc(reviewId);
      const metadataUpdate = {};

      if (!review.shopId) {
        metadataUpdate.shopId = shopId;
      }

      if (typeof review.sellerViewed !== "boolean") {
        metadataUpdate.sellerViewed = false;
      }

      if (Object.keys(metadataUpdate).length > 0) {
        await reviewRef.update(metadataUpdate);
      }

      const customerName = String(
        review.isAnonymous ? "Khách hàng" : (review.userName || "Khách hàng")
      );

      await sendSellerNotification({
        sellerId,
        type: "review",
        subtype: "new_review",
        title: "Shop có đánh giá sản phẩm mới",
        body: `${customerName} vừa đánh giá sản phẩm của cửa hàng.`,
        data: {
          reviewId,
          productId,
          shopId,
          target: "seller_reviews",
          recipientRole: "SELLER",
        },
        notificationId: `seller_review_${reviewId}`,
      });
    }
  );




