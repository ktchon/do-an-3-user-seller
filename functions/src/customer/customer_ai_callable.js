
const admin = require("firebase-admin");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");

const {
  generateCustomerShoppingAnswer,
} = require("./customer_ai_service");

const db = admin.firestore();
const FieldValue = admin.firestore.FieldValue;

const GROQ_API_KEY = defineSecret("GROQ_API_KEY");

const conversationsRef = db.collection("CustomerAIConversations");

function asText(value, maxLength = 2000) {
  if (value === null || value === undefined) return "";
  return String(value).trim().slice(0, maxLength);
}

function normalizeClientMessageId(value) {
  const id = asText(value, 100);

  if (!id || !/^[a-zA-Z0-9_-]+$/.test(id)) {
    throw new HttpsError(
      "invalid-argument",
      "clientMessageId không hợp lệ."
    );
  }

  return id;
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
    .filter((message) =>
      ["USER", "ASSISTANT"].includes(message.role) &&
      asText(message.content)
    )
    .map((message) => ({
      role: message.role === "USER" ? "user" : "assistant",
      content: asText(message.content, 2000),
    }));
}

exports.sendCustomerAIMessage = onCall(
  {
    secrets: [GROQ_API_KEY],
    timeoutSeconds: 90,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Bạn cần đăng nhập để sử dụng Trợ lý AI."
      );
    }

    const customerId = request.auth.uid;
    const question = asText(request.data?.message, 2000);
    const requestedConversationId = asText(
      request.data?.conversationId,
      150
    );

    const clientMessageId = normalizeClientMessageId(
      request.data?.clientMessageId
    );

    if (!question) {
      throw new HttpsError(
        "invalid-argument",
        "Vui lòng nhập câu hỏi."
      );
    }

    let conversationRef;

    if (requestedConversationId) {
      conversationRef = conversationsRef.doc(
        requestedConversationId
      );

      const conversationSnapshot = await conversationRef.get();

      if (!conversationSnapshot.exists) {
        throw new HttpsError(
          "not-found",
          "Không tìm thấy cuộc hội thoại."
        );
      }

      if (conversationSnapshot.data().customerId !== customerId) {
        throw new HttpsError(
          "permission-denied",
          "Bạn không có quyền truy cập hội thoại này."
        );
      }
    } else {
      conversationRef = conversationsRef.doc();

      await conversationRef.create({
        customerId,
        title: question.slice(0, 80),
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
        lastMessage: question,
        messageCount: 0,
      });
    }

    const messagesRef = conversationRef.collection("Messages");
    const userMessageRef = messagesRef.doc(
      `user_${clientMessageId}`
    );

    // Claim request để tránh xử lý trùng khi client gửi lại.
    const claim = await db.runTransaction(async (transaction) => {
      const [conversationSnapshot, userMessageSnapshot] =
        await Promise.all([
          transaction.get(conversationRef),
          transaction.get(userMessageRef),
        ]);

      if (!conversationSnapshot.exists) {
        throw new HttpsError(
          "not-found",
          "Cuộc hội thoại không còn tồn tại."
        );
      }

      if (
        conversationSnapshot.data().customerId !== customerId
      ) {
        throw new HttpsError(
          "permission-denied",
          "Bạn không có quyền truy cập hội thoại này."
        );
      }

      if (userMessageSnapshot.exists) {
        const existing = userMessageSnapshot.data();

        if (existing.content !== question) {
          throw new HttpsError(
            "already-exists",
            "clientMessageId đã được sử dụng cho câu hỏi khác."
          );
        }

        if (existing.status === "COMPLETED") {
          return {
            completed: true,
            responseMessageId: existing.responseMessageId,
          };
        }

        if (existing.status === "PROCESSING") {
          throw new HttpsError(
            "aborted",
            "Câu hỏi đang được xử lý. Vui lòng chờ."
          );
        }

        transaction.update(userMessageRef, {
          status: "PROCESSING",
          processingAt: FieldValue.serverTimestamp(),
        });

        return { completed: false };
      }

      transaction.create(userMessageRef, {
        role: "USER",
        content: question,
        createdAt: FieldValue.serverTimestamp(),
        status: "PROCESSING",
        clientMessageId,
      });

      return { completed: false };
    });

    // Trả lại kết quả cũ nếu request được gửi lại sau khi hoàn tất.
    if (claim.completed) {
      const responseSnapshot = claim.responseMessageId
        ? await messagesRef.doc(claim.responseMessageId).get()
        : null;

      if (responseSnapshot?.exists) {
        const response = responseSnapshot.data();

        return {
          success: true,
          conversationId: conversationRef.id,
          userMessageId: userMessageRef.id,
          assistantMessageId: responseSnapshot.id,
          content: response.content,
          productIds: response.productIds || [],
          intent: response.intent || "IN_SCOPE",
          model: response.model || "",
        };
      }
    }

    try {
      let history = await loadHistory(conversationRef.id);

      // Không đưa câu hỏi hiện tại vào history lần thứ hai.
      if (
        history.length > 0 &&
        history[history.length - 1].role === "user" &&
        history[history.length - 1].content === question
      ) {
        history = history.slice(0, -1);
      }

      const result = await generateCustomerShoppingAnswer({
        db,
        question,
        history,
        apiKey: GROQ_API_KEY.value(),
      });

      const assistantMessageRef = messagesRef.doc();

      await db.runTransaction(async (transaction) => {
        const [conversationSnapshot, userSnapshot] =
          await Promise.all([
            transaction.get(conversationRef),
            transaction.get(userMessageRef),
          ]);

        if (
          !conversationSnapshot.exists ||
          !userSnapshot.exists
        ) {
          throw new HttpsError(
            "not-found",
            "Không tìm thấy dữ liệu hội thoại."
          );
        }

        if (
          conversationSnapshot.data().customerId !== customerId
        ) {
          throw new HttpsError(
            "permission-denied",
            "Bạn không có quyền ghi vào hội thoại này."
          );
        }

        transaction.create(assistantMessageRef, {
          role: "ASSISTANT",
          content: result.content,
          productIds: result.productIds,
          createdAt: FieldValue.serverTimestamp(),
          status: "COMPLETED",
          model: result.model,
          intent: result.intent,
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
        productIds: result.productIds,
        intent: result.intent,
        model: result.model,
      };
    } catch (error) {
      console.error("[CustomerAI] Error:", error);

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
