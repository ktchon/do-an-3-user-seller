
const admin = require("firebase-admin");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");

const { generateFaqAnswer } = require("./groq_faq_service");

const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;
const Timestamp = admin.firestore.Timestamp;

const GROQ_API_KEY = defineSecret("GROQ_API_KEY");

const AI_ACTIVE = "AI_ACTIVE";
const SELLER_HANDLING = "SELLER_HANDLING";
const AI_PAUSED = "AI_PAUSED";

function normalize(value) {
  return String(value || "").trim().toUpperCase();
}

function getMillis(value) {
  return value && typeof value.toMillis === "function"
    ? value.toMillis()
    : 0;
}

async function processConversationMessage(event) {
  const messageSnapshot = event.data;
  if (!messageSnapshot) return;

  const { conversationId, messageId } = event.params;

  const conversationRef = db.collection("Conversations").doc(conversationId);
  const messageRef = conversationRef.collection("Messages").doc(messageId);

  // ------------------------------------------------------------
  // 1. Đồng bộ lastMessage, unread count và xác thực người gửi.
  // ------------------------------------------------------------

  const baseResult = await db.runTransaction(async (transaction) => {
    const [messageDoc, conversationDoc] = await Promise.all([
      transaction.get(messageRef),
      transaction.get(conversationRef),
    ]);

    if (!messageDoc.exists || !conversationDoc.exists) {
      return null;
    }

    const message = messageDoc.data();
    const conversation = conversationDoc.data();

    const senderType = normalize(message.senderType);
    const messageType = normalize(message.messageType);

    const senderId = String(message.senderId || "");
    const customerId = String(conversation.customerId || "");
    const sellerId = String(conversation.sellerId || "");

    if (!customerId || !sellerId || !senderId) {
      throw new Error(`Invalid participants: ${conversationId}`);
    }

    if (!["CUSTOMER", "SELLER", "AI", "SYSTEM"].includes(senderType)) {
      throw new Error(`Invalid senderType: ${senderType}`);
    }

    if (senderType === "CUSTOMER" && senderId !== customerId) {
      throw new Error("Customer senderId mismatch.");
    }

    if (senderType === "SELLER" && senderId !== sellerId) {
      throw new Error("Seller senderId mismatch.");
    }

    if (senderType === "AI" && senderId !== "AI") {
      throw new Error("AI senderId must be AI.");
    }

    const update = {};

    if (message.processedAt == null) {
      const content = String(message.content || "").trim();

      const lastMessageText =
        content ||
        (messageType === "IMAGE"
          ? "Đã gửi hình ảnh"
          : messageType === "PRODUCT"
            ? "Đã gửi sản phẩm"
            : "Tin nhắn mới");

      if (!message.createdAt) {
        throw new Error(`Message ${messageId} is missing createdAt.`);
      }

      const currentLastMessageAt = getMillis(conversation.lastMessageAt);
      const newMessageAt = getMillis(message.createdAt);

      if (!currentLastMessageAt || newMessageAt >= currentLastMessageAt) {
        update.lastMessage = lastMessageText;
        update.lastMessageType = messageType;
        update.lastSenderType = senderType;
        update.lastMessageAt = message.createdAt;
      }

      const messageData = messageSnapshot.data();

      // Chỉ tăng unread nếu message chưa được đọc.
      if (messageData.readAt == null) {
        if (senderType === "CUSTOMER") {
          update.sellerUnreadCount = FieldValue.increment(1);
        } else if (
          senderType === "SELLER" ||
          senderType === "AI"
        ) {
          update.customerUnreadCount = FieldValue.increment(1);
        }
      }

      update.updatedAt = FieldValue.serverTimestamp();

      // Seller gửi tin nhắn đồng nghĩa Seller đang tiếp quản.
      if (senderType === "SELLER") {
        update.aiStatus = SELLER_HANDLING;
        update.aiStatusUpdatedAt = FieldValue.serverTimestamp();
      }

      transaction.update(conversationRef, update);

      const contextualProductId = String(
      conversation.activeProductId ||
      conversation.initialProductId ||
      ""
    );

    if (senderType === "SELLER") {
      const existingSuggestedIds = Array.isArray(message.suggestedProductIds)
        ? message.suggestedProductIds
            .map((id) => String(id || "").trim())
            .filter(Boolean)
        : [];

      const sellerProductIds = existingSuggestedIds.length > 0
        ? existingSuggestedIds
        : [
            String(message.productId || contextualProductId).trim(),
          ].filter(Boolean);

      transaction.update(messageRef, {
        processedAt: FieldValue.serverTimestamp(),
        suggestedProductIds: [...new Set(sellerProductIds)].slice(0, 3),
        ...(message.productId || !contextualProductId
          ? {}
          : { productId: contextualProductId }),
      });
    } else {
      transaction.update(messageRef, {
        processedAt: FieldValue.serverTimestamp(),
      });
    }
    }

    return {
      senderType,
      messageType,
      message,
      conversation,
    };
  });

  if (!baseResult) return;

  // ------------------------------------------------------------
  // 2. Chỉ Customer gửi TEXT mới được kích hoạt AI.
  // ------------------------------------------------------------

  if (
    baseResult.senderType !== "CUSTOMER" ||
    baseResult.messageType !== "TEXT" ||
    !String(baseResult.message.content || "").trim()
  ) {
    return;
  }

  // ------------------------------------------------------------
  // 3. Claim yêu cầu AI theo từng Message.
  // ------------------------------------------------------------

  const claim = await db.runTransaction(async (transaction) => {
    const [messageDoc, conversationDoc] = await Promise.all([
      transaction.get(messageRef),
      transaction.get(conversationRef),
    ]);

    if (!messageDoc.exists || !conversationDoc.exists) return null;

    const message = messageDoc.data();
    const conversation = conversationDoc.data();

    const conversationStatus = normalize(conversation.status);
    const aiStatus = normalize(conversation.aiStatus || AI_ACTIVE);
    const requestStatus = normalize(message.aiRequestStatus);

    if (conversationStatus !== "ACTIVE" || aiStatus !== AI_ACTIVE) {
      if (!["COMPLETED", "SKIPPED"].includes(requestStatus)) {
        transaction.update(messageRef, {
          aiRequestStatus: "SKIPPED",
          aiSkippedAt: FieldValue.serverTimestamp(),
        });
      }
      return null;
    }

    if (["COMPLETED", "SKIPPED"].includes(requestStatus)) {
      return null;
    }

    // Chống xử lý đồng thời cùng một Message.
    const processingAt = getMillis(message.aiProcessingAt);

    const processingIsFresh =
      requestStatus === "PROCESSING" &&
      processingAt > Date.now() - 90000;

    if (processingIsFresh) return null;

    transaction.update(messageRef, {
      aiRequestStatus: "PROCESSING",
      aiProcessingAt: FieldValue.serverTimestamp(),
      aiProcessingEventId: event.id,
      aiAttemptCount: FieldValue.increment(1),
    });

    return {
      conversation,
      message,
    };
  });

  if (!claim) return;

  // ------------------------------------------------------------
  // 4. Gọi Groq ở ngoài Firestore transaction.
  // ------------------------------------------------------------

  let aiResult;

  try {
    aiResult = await generateFaqAnswer({
      db,
      conversationId,
      conversation: claim.conversation,
      apiKey: GROQ_API_KEY.value(),
    });
  } catch (error) {
    console.error(
      `[Chat AI] Groq error in ${conversationId}/${messageId}:`,
      error.response?.data || error.message
    );

    aiResult = {
      content:
        "Xin lỗi, hiện tại trợ lý chưa thể xử lý câu hỏi này. " +
        "Bạn có thể thử lại sau hoặc chọn chức năng Gặp người bán " +
        "để được hỗ trợ trực tiếp nhé.",
      productId:
      claim.conversation.activeProductId ||
      claim.conversation.initialProductId ||
      "",
      model: "fallback",
      fallback: true,
    };
  }

  // ------------------------------------------------------------
  // 5. Kiểm tra trạng thái lần cuối trước khi ghi AI Message.
  //    Nếu Seller đã tiếp quản thì tuyệt đối không ghi câu trả lời.
  // ------------------------------------------------------------

  const aiMessageRef = conversationRef
  .collection("Messages")
  .doc(`ai_${messageId}`);

  await db.runTransaction(async (transaction) => {
    const [messageDoc, conversationDoc, existingAIMessageDoc] =
    await Promise.all([
      transaction.get(messageRef),
      transaction.get(conversationRef),
      transaction.get(aiMessageRef),
    ]);

    if (!messageDoc.exists || !conversationDoc.exists) return;

    const currentMessage = messageDoc.data();
    const conversation = conversationDoc.data();

    const aiStatus = normalize(conversation.aiStatus || AI_ACTIVE);
    const conversationStatus = normalize(conversation.status);

    if (
      aiStatus !== AI_ACTIVE ||
      conversationStatus !== "ACTIVE" ||
      normalize(currentMessage.aiRequestStatus) !== "PROCESSING"
    ) {
      transaction.update(messageRef, {
        aiRequestStatus: "SKIPPED",
        aiSkippedAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    // Không để phản hồi của một câu hỏi cũ xuất hiện sau câu hỏi mới hơn.
    const latestMessageAt = getMillis(conversation.lastMessageAt);
    const currentMessageAt = getMillis(currentMessage.createdAt);

    if (latestMessageAt > currentMessageAt) {
      transaction.update(messageRef, {
        aiRequestStatus: "SKIPPED",
        aiSkippedAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    transaction.create(aiMessageRef, {
      clientMessageId: `ai_${messageId}`,
      senderId: "AI",
      senderType: "AI",
      messageType: "TEXT",
      content: aiResult.content,
      productId: aiResult.productId || null,
      replyToMessageId: messageId,
      aiMetadata: {
        model: aiResult.model,
        fallback: aiResult.fallback === true,
        source: "SHOP_PRODUCT_CONTEXT",
      },
      createdAt: FieldValue.serverTimestamp(),
      readAt: null,
      suggestedProductIds: aiResult.productId
        ? [aiResult.productId]
        : [],
      deliveryStatus: "SENT",
      deliveredAt: null,
      readAt: null,
          });

    transaction.update(messageRef, {
    aiRequestStatus: "COMPLETED",      
    aiCompletedAt: FieldValue.serverTimestamp(),
    });

    transaction.update(conversationRef, {
      aiLastResponseAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

exports.onConversationMessageCreated = onDocumentCreated(
  {
    document: "Conversations/{conversationId}/Messages/{messageId}",
    secrets: [GROQ_API_KEY],
    timeoutSeconds: 90,
    memory: "512MiB",
    retry: true,
  },
  processConversationMessage
);

// ============================================================
// CALLABLE: CUSTOMER YÊU CẦU SELLER TIẾP QUẢN
// ============================================================

exports.requestSeller = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Bạn cần đăng nhập.");
  }

  const conversationId = String(request.data?.conversationId || "").trim();

  if (!conversationId) {
    throw new HttpsError("invalid-argument", "Thiếu conversationId.");
  }

  const ref = db.collection("Conversations").doc(conversationId);

  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);

    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Không tìm thấy cuộc trò chuyện.");
    }

    const conversation = snapshot.data();

    if (conversation.customerId !== request.auth.uid) {
      throw new HttpsError("permission-denied", "Bạn không thuộc cuộc trò chuyện này.");
    }

    if (normalize(conversation.status) !== "ACTIVE") {
      throw new HttpsError("failed-precondition", "Cuộc trò chuyện đã đóng.");
    }

    transaction.update(ref, {
      aiStatus: SELLER_HANDLING,
      aiStatusUpdatedAt: FieldValue.serverTimestamp(),
      sellerRequestedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  return { success: true, aiStatus: SELLER_HANDLING };
});

// ============================================================
// CALLABLE: SELLER KẾT THÚC TIẾP QUẢN, BẬT LẠI AI
// ============================================================

exports.finishSellerHandling = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Bạn cần đăng nhập.");
  }

  const conversationId = String(request.data?.conversationId || "").trim();

  if (!conversationId) {
    throw new HttpsError("invalid-argument", "Thiếu conversationId.");
  }

  const ref = db.collection("Conversations").doc(conversationId);

  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);

    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Không tìm thấy cuộc trò chuyện.");
    }

    const conversation = snapshot.data();

    if (conversation.sellerId !== request.auth.uid) {
      throw new HttpsError("permission-denied", "Bạn không phải Seller của Shop.");
    }

    if (normalize(conversation.status) !== "ACTIVE") {
      throw new HttpsError("failed-precondition", "Cuộc trò chuyện đã đóng.");
    }

    transaction.update(ref, {
      aiStatus: AI_ACTIVE,
      aiStatusUpdatedAt: FieldValue.serverTimestamp(),
      sellerFinishedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  return { success: true, aiStatus: AI_ACTIVE };
});

// ============================================================
// CALLABLE: SELLER TẠM DỪNG AI
// ============================================================

exports.pauseConversationAI = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Bạn cần đăng nhập.");
  }

  const conversationId = String(request.data?.conversationId || "").trim();

  if (!conversationId) {
    throw new HttpsError("invalid-argument", "Thiếu conversationId.");
  }

  const ref = db.collection("Conversations").doc(conversationId);

  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);

    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Không tìm thấy cuộc trò chuyện.");
    }

    const conversation = snapshot.data();

    if (conversation.sellerId !== request.auth.uid) {
      throw new HttpsError("permission-denied", "Không có quyền thao tác.");
    }

    transaction.update(ref, {
      aiStatus: AI_PAUSED,
      aiStatusUpdatedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  return { success: true, aiStatus: AI_PAUSED };
});

// ============================================================
// CALLABLE: SELLER BẬT LẠI AI SAU KHI TẠM DỪNG
// ============================================================

exports.resumeConversationAI = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Bạn cần đăng nhập.");
  }

  const conversationId = String(request.data?.conversationId || "").trim();

  if (!conversationId) {
    throw new HttpsError("invalid-argument", "Thiếu conversationId.");
  }

  const ref = db.collection("Conversations").doc(conversationId);

  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);

    if (!snapshot.exists) {
      throw new HttpsError("not-found", "Không tìm thấy cuộc trò chuyện.");
    }

    const conversation = snapshot.data();

    if (conversation.sellerId !== request.auth.uid) {
      throw new HttpsError("permission-denied", "Không có quyền thao tác.");
    }

    transaction.update(ref, {
      aiStatus: AI_ACTIVE,
      aiStatusUpdatedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  return { success: true, aiStatus: AI_ACTIVE };
});
