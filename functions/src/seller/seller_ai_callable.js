
const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");

const {
  sanitizeContext,
  generateBusinessAnswer,
} = require("./seller_ai_service");

const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;

const GROQ_API_KEY = defineSecret("GROQ_API_KEY");

const conversationsRef = db.collection("SellerAIConversations");

function asText(value, maxLength = 2000) {
  if (value === null || value === undefined) return "";
  return String(value).trim().slice(0, maxLength);
}

function normalizeClientMessageId(value) {
  const id = asText(value, 100);

  if (!id) return "";

  if (!/^[a-zA-Z0-9_-]+$/.test(id)) {
    throw new HttpsError(
      "invalid-argument",
      "clientMessageId không hợp lệ."
    );
  }

  return id;
}

async function verifySellerShop(sellerId, shopId) {
  const shopSnapshot = await db
    .collection("Shops")
    .doc(shopId)
    .get();

  if (!shopSnapshot.exists) {
    throw new HttpsError("not-found", "Không tìm thấy cửa hàng.");
  }

  const shop = shopSnapshot.data();

  if (shop.ownerId !== sellerId) {
    throw new HttpsError(
      "permission-denied",
      "Bạn không có quyền truy cập cửa hàng này."
    );
  }

  if (String(shop.status || "").toUpperCase() !== "ACTIVE") {
    throw new HttpsError(
      "failed-precondition",
      "Cửa hàng chưa ở trạng thái hoạt động."
    );
  }

  return shop;
}

async function loadHistory(conversationId) {
  const snapshot = await conversationsRef
    .doc(conversationId)
    .collection("Messages")
    .orderBy("createdAt", "desc")
    .limit(12)
    .get();

  return snapshot.docs
    .reverse()
    .map((doc) => doc.data())
    .filter((message) => {
      return (
        ["USER", "ASSISTANT"].includes(message.role) &&
        asText(message.content)
      );
    })
    .map((message) => ({
      role: message.role === "USER" ? "user" : "assistant",
      content: asText(message.content, 2000),
    }));
}

exports.sendSellerAIMessage = onCall(
  {
    secrets: [GROQ_API_KEY],
    timeoutSeconds: 90,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bạn cần đăng nhập."
      );
    }

    const sellerId = request.auth.uid;
    const shopId = asText(request.data?.shopId, 150);
    const conversationId = asText(
      request.data?.conversationId,
      150
    );
    const question = asText(
      request.data?.message,
      2000
    );

    const clientMessageId = normalizeClientMessageId(
      request.data?.clientMessageId
    );

    if (!shopId || !question) {
      throw new HttpsError(
        "invalid-argument",
        "Thiếu shopId hoặc nội dung câu hỏi."
      );
    }

    await verifySellerShop(sellerId, shopId);

    // Tạo hội thoại mới nếu chưa có conversationId.
    const conversationRef = conversationId
      ? conversationsRef.doc(conversationId)
      : conversationsRef.doc();

    if (conversationId) {
      const conversationSnapshot = await conversationRef.get();

      if (!conversationSnapshot.exists) {
        throw new HttpsError(
          "not-found",
          "Không tìm thấy cuộc hội thoại."
        );
      }

      const conversation = conversationSnapshot.data();

      if (
        conversation.sellerId !== sellerId ||
        conversation.shopId !== shopId
      ) {
        throw new HttpsError(
          "permission-denied",
          "Bạn không có quyền truy cập hội thoại này."
        );
      }
    } else {
      await conversationRef.set({
        sellerId,
        shopId,
        title: question.slice(0, 80),
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
        lastMessage: question,
        messageCount: 0,
      });
    }

    const messagesRef = conversationRef.collection("Messages");

    const userMessageRef = clientMessageId
      ? messagesRef.doc(`user_${clientMessageId}`)
      : messagesRef.doc();

    const assistantMessageRef = messagesRef.doc();

    // Lưu câu hỏi trước khi gọi Groq.
    await userMessageRef.set({
      role: "USER",
      content: question,
      createdAt: FieldValue.serverTimestamp(),
      status: "SENT",
    });

    try {
      const context = sanitizeContext(
        request.data?.businessContext || {}
      );

      if (!context.shopName) {
        throw new HttpsError(
          "failed-precondition",
          "Không nhận được dữ liệu phân tích hợp lệ của cửa hàng."
        );
      }

      const history = await loadHistory(conversationRef.id);

      // loadHistory đã bao gồm câu hỏi vừa ghi.
      // Loại câu hỏi cuối khỏi history vì generateBusinessAnswer
      // sẽ thêm câu hỏi này vào cuối request.
      if (
        history.length > 0 &&
        history[history.length - 1].role === "user" &&
        history[history.length - 1].content === question
      ) {
        history.pop();
      }

      const result = await generateBusinessAnswer({
        question,
        history,
        context,
        apiKey: GROQ_API_KEY.value(),
      });

      await db.runTransaction(async (transaction) => {
        const conversationSnapshot = await transaction.get(
          conversationRef
        );

        if (!conversationSnapshot.exists) {
          throw new HttpsError(
            "not-found",
            "Cuộc hội thoại không còn tồn tại."
          );
        }

        const conversation = conversationSnapshot.data();

        if (
          conversation.sellerId !== sellerId ||
          conversation.shopId !== shopId
        ) {
          throw new HttpsError(
            "permission-denied",
            "Không có quyền ghi vào hội thoại này."
          );
        }

        transaction.create(assistantMessageRef, {
          role: "ASSISTANT",
          content: result.content,
          model: result.model,
          intent: result.intent,
          status: "COMPLETED",
          createdAt: FieldValue.serverTimestamp(),
        });

        transaction.update(userMessageRef, {
          status: "COMPLETED",
          responseMessageId: assistantMessageRef.id,
        });

        transaction.update(conversationRef, {
          lastMessage: result.content.slice(0, 300),
          updatedAt: FieldValue.serverTimestamp(),
          messageCount: FieldValue.increment(2),
        });
      });

      return {
        success: true,
        conversationId: conversationRef.id,
        userMessageId: userMessageRef.id,
        assistantMessageId: assistantMessageRef.id,
        content: result.content,
        intent: result.intent,
        model: result.model,
      };
    } catch (error) {
      console.error("[SellerAI] Error:", error);

      await userMessageRef.update({
        status: "FAILED",
        errorAt: FieldValue.serverTimestamp(),
      }).catch(() => {});

      if (error instanceof HttpsError) {
        throw error;
      }

      throw new HttpsError(
        "internal",
        "Trợ lý AI hiện chưa thể xử lý câu hỏi. Vui lòng thử lại."
      );
    }
  }
);
