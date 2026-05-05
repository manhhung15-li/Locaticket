import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const brevoApiKey = Deno.env.get("BREVO_API_KEY");

// ✅ Helper: Escape HTML để tránh XSS
function escapeHtml(text: string): string {
  const map: Record<string, string> = {
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#039;",
  };
  return text.replace(/[&<>"']/g, (char) => map[char]);
}

// ✅ Helper: Validate email format
function isValidEmail(email: string): boolean {
  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  return emailRegex.test(email);
}

serve(async (req) => {
  // Chỉ chấp nhận POST request
  if (req.method !== "POST") {
    return new Response(
      JSON.stringify({ error: "Method not allowed" }),
      { status: 405, headers: { "Content-Type": "application/json" } }
    );
  }

  try {
    // ✅ Kiểm tra BREVO_API_KEY có được set không
    if (!brevoApiKey) {
      console.error("BREVO_API_KEY is not set in environment variables");
      return new Response(
        JSON.stringify({ error: "Server configuration error" }),
        { status: 500, headers: { "Content-Type": "application/json" } }
      );
    }

    // ✅ Parse request body với error handling
    let requestData;
    try {
      requestData = await req.json();
    } catch (e) {
      return new Response(
        JSON.stringify({ error: "Invalid JSON in request body" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    const { email, workspaceName, invitationLink, invitedByName } = requestData;

    // ✅ Validate tất cả required fields
    if (!email || !workspaceName || !invitationLink || !invitedByName) {
      return new Response(
        JSON.stringify({ 
          error: "Missing required fields: email, workspaceName, invitationLink, invitedByName" 
        }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // ✅ Validate email format
    if (!isValidEmail(email)) {
      return new Response(
        JSON.stringify({ error: "Invalid email address format" }),
        { status: 400, headers: { "Content-Type": "application/json" } }
      );
    }

    // ✅ Escape HTML để tránh XSS
    const escapedWorkspaceName = escapeHtml(workspaceName);
    const escapedInvitedByName = escapeHtml(invitedByName);
    const escapedInvitationLink = invitationLink;

    const htmlContent = `
<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8">
  <style>
    body { font-family: Arial, sans-serif; color: #333; }
    .container { max-width: 600px; margin: 0 auto; padding: 20px; }
    .header { background-color: #2563eb; color: white; padding: 20px; border-radius: 8px 8px 0 0; text-align: center; }
    .content { padding: 20px; border: 1px solid #eee; border-top: none; }
    .cta { display: inline-block; padding: 12px 30px; background-color: #2563eb; color: white; text-decoration: none; border-radius: 5px; font-weight: bold; }
    .footer { color: #999; font-size: 12px; margin-top: 20px; }
  </style>
</head>
<body>
  <div class="container">
    <div class="header">
      <h1>🎉 Lời Mời Tham Gia Workspace</h1>
    </div>
    <div class="content">
      <p>Xin chào,</p>
      <p>Bạn được mời bởi <strong>${escapedInvitedByName}</strong> tham gia quản lý công ty trên hệ thống LocaTicket.</p>
      <p><strong>Công ty:</strong> ${escapedWorkspaceName}</p>
      <div style="text-align: center; margin: 30px 0;">
        <a href="${escapedInvitationLink}" class="cta">✓ Chấp Nhận Lời Mời</a>
      </div>
      <p style="color: #666; font-size: 12px; margin-top: 30px;">Lời mời này sẽ hết hạn trong 7 ngày.</p>
    </div>
    <div class="footer">
      <p>© 2026 LocaTicket. All rights reserved.</p>
    </div>
  </div>
</body>
</html>
    `;

    //  Gọi Brevo API
    const brevoResponse = await fetch("https://api.brevo.com/v3/smtp/email", {
      method: "POST",
      headers: {
        "accept": "application/json",
        "api-key": brevoApiKey,
        "content-type": "application/json",
      },
      body: JSON.stringify({
        sender: { name: "LocaTicket", email: "anhhung0501@gmail.com" },
        to: [{ email: email }],
        subject: `Bạn được mời tham gia: ${escapedWorkspaceName}`,
        htmlContent: htmlContent,
      }),
    });

    //  Kiểm tra response từ Brevo
    if (!brevoResponse.ok) {
      const errorData = await brevoResponse.json();
      console.error("Brevo API Error:", errorData);
      throw new Error(
        `Brevo API returned status ${brevoResponse.status}: ${JSON.stringify(errorData)}`
      );
    }

    const brevoData = await brevoResponse.json();
    console.log("Email sent successfully:", brevoData);

    return new Response(
      JSON.stringify({ 
        success: true, 
        message: "Email sent successfully",
        messageId: brevoData.messageId 
      }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    const errorMessage = error instanceof Error ? error.message : "Unknown error";
    console.error("Function Error:", errorMessage);
    return new Response(
      JSON.stringify({ error: errorMessage }),
      { status: 500, headers: { "Content-Type": "application/json" } }
    );
  }
});