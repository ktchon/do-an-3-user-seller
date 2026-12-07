
const admin = require("firebase-admin");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");

const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;

/**
 * Thống kê:
 * - Mẫu số: số cuộc trò chuyện có ít nhất một tin CUSTOMER.
 * - Tử số: số cuộc trò chuyện trong đó SELLER đã phản hồi ít nhất một lần.
 *
 * AI không được tính là phản hồi của Seller.
 * Mỗi conversation chỉ được tính tối đa một lần ở mỗi chỉ số.
 */
exports.onConversationResponseMetricsCreated = onDocumentCreated(
  "Conversations/{conversationId}/Messages/{messageId}",
  async (event) => {
    const message = event.data?.data();
    if (!message) return;

    const senderType = String(message.senderType || "").toUpperCase();

    if (senderType !== "CUSTOMER" && senderType !== "SELLER") {
      return;
    }

    const { conversationId } = event.params;
    const conversationRef = db.collection("Conversations").doc(conversationId);

    await db.runTransaction(async (transaction) => {
      const conversationSnap = await transaction.get(conversationRef);
      if (!conversationSnap.exists) return;

      const conversation = conversationSnap.data() || {};
      const shopId = String(conversation.shopId || "").trim();

      if (!shopId) {
        console.warn(`[ChatMetrics] Conversation ${conversationId} thiếu shopId`);
        return;
      }

      const shopRef = db.collection("Shops").doc(shopId);
      const shopSnap = await transaction.get(shopRef);

      if (!shopSnap.exists) {
        console.warn(`[ChatMetrics] Không tìm thấy Shop ${shopId}`);
        return;
      }

      const updates = {};
      let denominatorDelta = 0;
      let numeratorDelta = 0;

      if (senderType === "CUSTOMER" &&
          conversation.customerInitiatedForMetrics !== true) {
        updates.customerInitiatedForMetrics = true;
        updates.customerInitiatedAt = FieldValue.serverTimestamp();
        denominatorDelta = 1;
      }

      if (
        senderType === "SELLER" &&
        conversation.customerInitiatedForMetrics === true &&
        conversation.sellerRespondedForMetrics !== true
      ) {
        updates.sellerRespondedForMetrics = true;
        updates.sellerFirstRespondedAt = FieldValue.serverTimestamp();
        numeratorDelta = 1;
      }

      if (Object.keys(updates).length === 0) return;

      const shop = shopSnap.data() || {};

      const oldDenominator = Number(shop.chatResponseConversationCount || 0);
      const oldNumerator = Number(shop.chatRespondedConversationCount || 0);

      const nextDenominator = oldDenominator + denominatorDelta;
      const nextNumerator = oldNumerator + numeratorDelta;

      const responseRate = nextDenominator > 0
        ? Math.round((nextNumerator / nextDenominator) * 10000) / 100
        : null;

      transaction.update(conversationRef, updates);

      transaction.set(shopRef, {
        chatResponseConversationCount: nextDenominator,
        chatRespondedConversationCount: nextNumerator,
        chatResponseRate: responseRate,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    });
  }
);
