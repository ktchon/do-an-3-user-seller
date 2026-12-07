
const admin = require("firebase-admin");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");

const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;
const Timestamp = admin.firestore.Timestamp;

function getDisplayName(user = {}) {
  const firstName = user.FirstName || user.firstName || "";
  const lastName = user.LastName || user.lastName || "";
  const fullName = `${firstName} ${lastName}`.trim();

  return (
    fullName ||
    user.Username ||
    user.username ||
    user.Email ||
    user.email ||
    "Người dùng"
  );
}

function getMessagePreview(message = {}) {
  const type = String(message.messageType || "TEXT").toUpperCase();
  const content = String(message.content || "").trim();

  if (content) return content;
  if (type === "IMAGE") return "Đã gửi hình ảnh";
  if (type === "PRODUCT") return "Đã gửi sản phẩm";

  return "Bạn có tin nhắn mới";
}

exports.onConversationMessageNotificationCreated = onDocumentCreated(
  {
    document: "Conversations/{conversationId}/Messages/{messageId}",
    retry: true,
  },
  async (event) => {
    const messageSnapshot = event.data;
    if (!messageSnapshot) return;

    const { conversationId, messageId } = event.params;
    const message = messageSnapshot.data();

    const senderType = String(message.senderType || "").toUpperCase();
    const senderId = String(message.senderId || "");

    // Không gửi thông báo cho AI hoặc SYSTEM.
    if (!["CUSTOMER", "SELLER"].includes(senderType)) return;

    const conversationRef = db
      .collection("Conversations")
      .doc(conversationId);

    const conversationSnapshot = await conversationRef.get();
    if (!conversationSnapshot.exists) return;

    const conversation = conversationSnapshot.data();

    const customerId = String(conversation.customerId || "");
    const sellerId = String(conversation.sellerId || "");
    const shopId = String(conversation.shopId || "");

    if (!customerId || !sellerId || !shopId) {
      throw new Error(`Invalid Conversation participants: ${conversationId}`);
    }

    let recipientId;
    let title;
    let senderAvatar = null;

    if (senderType === "CUSTOMER") {
      if (senderId !== customerId) {
        throw new Error("Customer senderId does not match Conversation.");
      }

      recipientId = sellerId;

      const customerSnapshot = await db
        .collection("Users")
        .doc(customerId)
        .get();

      const customer = customerSnapshot.data() || {};

      title = getDisplayName(customer);
      senderAvatar =
        customer.ProfilePicture ||
        customer.profilePicture ||
        null;
    } else {
      if (senderId !== sellerId) {
        throw new Error("Seller senderId does not match Conversation.");
      }

      recipientId = customerId;

      const shopSnapshot = await db
        .collection("Shops")
        .doc(shopId)
        .get();

      const shop = shopSnapshot.data() || {};

      title = shop.name || "Cửa hàng";
      senderAvatar = shop.logo || null;
    }

    if (!recipientId || recipientId === senderId) return;

    const messageRef = conversationRef
    .collection("Messages")
    .doc(messageId);

  // Dùng chính Message làm nơi lưu trạng thái gửi FCM.
  // Không tạo document trong Notifications.
  const shouldSend = await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(messageRef);

    if (!snapshot.exists) return false;

    const currentMessage = snapshot.data();
    const now = Timestamp.now();

    if (["SENT", "SKIPPED"].includes(currentMessage.pushStatus)) {
      return false;
    }

    const leaseUntil = currentMessage.pushLeaseUntil;

    if (
      currentMessage.pushStatus === "SENDING" &&
      leaseUntil &&
      leaseUntil.toMillis() > now.toMillis()
    ) {
      return false;
    }

    transaction.update(messageRef, {
      pushStatus: "SENDING",
      pushLeaseUntil: Timestamp.fromMillis(now.toMillis() + 60 * 1000),
      pushAttemptCount: FieldValue.increment(1),
      pushUpdatedAt: FieldValue.serverTimestamp(),
    });

    return true;
  });

  if (!shouldSend) return;

  try {
    const recipientSnapshot = await db
      .collection("Users")
      .doc(recipientId)
      .get();

    if (!recipientSnapshot.exists) {
      await messageRef.update({
        pushStatus: "SKIPPED",
        pushLeaseUntil: FieldValue.delete(),
        pushUpdatedAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    const recipient = recipientSnapshot.data() || {};
    const fcmToken = recipient.fcmToken;

    if (!fcmToken) {
      await messageRef.update({
        pushStatus: "SKIPPED",
        pushLeaseUntil: FieldValue.delete(),
        pushUpdatedAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    await admin.messaging().send({
      token: fcmToken,
      notification: {
        title,
        body: getMessagePreview(message),
        ...(senderAvatar ? { imageUrl: senderAvatar } : {}),
      },
      data: {
        type: "chat",
        subtype: "message",
        conversationId,
        messageId,
        senderId,
        senderType,
      },
      android: {
        priority: "high",
        notification: {
          channelId: "chat_channel",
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

    await messageRef.update({
      pushStatus: "SENT",
      pushSentAt: FieldValue.serverTimestamp(),
      pushLeaseUntil: FieldValue.delete(),
      pushUpdatedAt: FieldValue.serverTimestamp(),
    });
  } catch (error) {
    const errorCode = error.code || "";

    const invalidToken = [
      "messaging/invalid-registration-token",
      "messaging/registration-token-not-registered",
    ].includes(errorCode);

    if (invalidToken) {
      await db.collection("Users").doc(recipientId).update({
        fcmToken: FieldValue.delete(),
      });
    }

    await messageRef.update({
      pushStatus: invalidToken ? "SKIPPED" : "PENDING",
      pushLeaseUntil: FieldValue.delete(),
      pushLastError: String(error.message || error),
      pushUpdatedAt: FieldValue.serverTimestamp(),
    });

    if (!invalidToken) throw error;
  }
  }
);
