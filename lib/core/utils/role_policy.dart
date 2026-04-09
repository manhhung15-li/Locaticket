class RolePolicy {
  // 1. Quyền thay đổi trạng thái phiếu (Chỉ người có chuyên môn)
  static bool canChangeTicketStatus(String role) {
    const allowedRoles = ['SUPER_ADMIN', 'ADMIN', 'MANAGER', 'HANDLER'];
    return allowedRoles.contains(role.toUpperCase());
  }

  // 2. Quyền giao việc cho Kỹ thuật viên
  static bool canAssignTicket(String role) {
    const allowedRoles = ['SUPER_ADMIN', 'ADMIN', 'MANAGER'];
    return allowedRoles.contains(role.toUpperCase());
  }

  // 3. Quyền xem trang Báo cáo thống kê
  static bool canViewAnalytics(String role) {
    const allowedRoles = ['SUPER_ADMIN', 'ADMIN', 'MANAGER'];
    return allowedRoles.contains(role.toUpperCase());
  }

  // 4. Kiểm tra xem có phải Nhân viên thường không
  static bool isStaff(String role) {
    return role.toUpperCase() == 'STAFF' || role.toUpperCase() == 'USER';
  }
}
