package vn.smartcook.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.Map;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;
import vn.smartcook.common.MediaUrlNormalizer;

@Service
public class AuthService {
    private final TaiKhoanRepository accountRepository;
    private final PhienDangNhapRepository sessionRepository;
    private final OtpService otpService;
    private final BCryptPasswordEncoder passwordEncoder = new BCryptPasswordEncoder(12);
    private final SecureRandom secureRandom = new SecureRandom();
    private TokenAuthFilter tokenAuthFilter;

    @Autowired(required = false)
    public void setTokenAuthFilter(TokenAuthFilter tokenAuthFilter) {
        this.tokenAuthFilter = tokenAuthFilter;
    }

    @Value("${smartcook.session.access-token-hours:24}")
    private long tokenHours = 24;

    @Value("${smartcook.auth.allow-legacy-email-register:true}")
    private boolean allowLegacyEmailRegister = true;

    public AuthService(
            TaiKhoanRepository accountRepository,
            PhienDangNhapRepository sessionRepository,
            OtpService otpService
    ) {
        this.accountRepository = accountRepository;
        this.sessionRepository = sessionRepository;
        this.otpService = otpService;
    }

    @Transactional
    public AuthResponse register(String fullName, String email, String password) {
        if (!allowLegacyEmailRegister) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Hệ thống yêu cầu đăng ký tài khoản và xác thực qua mã SMS OTP."
            );
        }
        String normalizedEmail = email.trim().toLowerCase();
        if (accountRepository.existsByEmailIgnoreCase(normalizedEmail)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email đã được sử dụng.");
        }
        TaiKhoan account = new TaiKhoan();
        account.setFullName(fullName.trim());
        account.setEmail(normalizedEmail);
        account.setPasswordHash(passwordEncoder.encode(password));
        account = accountRepository.save(account);
        return createSession(account);
    }

    @Transactional
    public OtpService.OtpDispatchResponse requestPhoneRegistrationOtp(
            String fullName,
            String rawPhone,
            String password,
            String email
    ) {
        validateRegistrationFields(fullName, password);
        String phone = OtpService.normalizeVietnamesePhone(rawPhone);
        if (accountRepository.existsByPhoneNumber(phone)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Số điện thoại này đã được đăng ký.");
        }
        if (email != null && !email.trim().isEmpty()) {
            String normEmail = email.trim().toLowerCase();
            if (accountRepository.existsByEmailIgnoreCase(normEmail)) {
                throw new ResponseStatusException(HttpStatus.CONFLICT, "Email đã được sử dụng.");
            }
        }
        return otpService.issueOtp(phone, "REGISTER");
    }

    /**
     * Xác thực OTP và tạo tài khoản.
     * Tuyệt đối KHÔNG tự động tạo phiên đăng nhập để người dùng đăng nhập thủ công.
     */
    @Transactional(noRollbackFor = ResponseStatusException.class)
    public RegisterVerifiedResponse verifyPhoneRegistrationOtp(
            String fullName,
            String rawPhone,
            String password,
            String otpCode,
            String email
    ) {
        validateRegistrationFields(fullName, password);
        String phone = OtpService.normalizeVietnamesePhone(rawPhone);
        if (accountRepository.existsByPhoneNumber(phone)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Số điện thoại này đã được đăng ký.");
        }
        String normEmail = (email != null && !email.trim().isEmpty()) ? email.trim().toLowerCase() : null;
        if (normEmail != null && accountRepository.existsByEmailIgnoreCase(normEmail)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email đã được sử dụng.");
        }

        otpService.verifyOtp(phone, "REGISTER", otpCode);

        TaiKhoan account = new TaiKhoan();
        account.setFullName(fullName.trim());
        account.setPhoneNumber(phone);
        account.setPhoneVerified(true);
        account.setEmail(normEmail);
        account.setPasswordHash(passwordEncoder.encode(password));
        accountRepository.save(account);

        return new RegisterVerifiedResponse(
                true,
                phone,
                "Xác thực số điện thoại và tạo tài khoản thành công. Vui lòng đăng nhập để tiếp tục."
        );
    }

    private static void validateRegistrationFields(String fullName, String password) {
        if (fullName == null || fullName.trim().length() < 2) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Họ và tên phải có ít nhất 2 ký tự.");
        }
        if (password == null || password.length() < 8) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mật khẩu phải có tối thiểu 8 ký tự.");
        }
    }

    @Transactional
    public AuthResponse login(String identifier, String password) {
        if (identifier == null || identifier.trim().isEmpty() || password == null || password.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập đầy đủ tài khoản và mật khẩu.");
        }
        String trimmed = identifier.trim();
        Optional<TaiKhoan> found;
        if (trimmed.contains("@")) {
            found = accountRepository.findByEmailIgnoreCase(trimmed.toLowerCase());
        } else {
            String phone = tryNormalizePhone(trimmed);
            found = phone != null ? accountRepository.findByPhoneNumber(phone) : Optional.empty();
        }

        TaiKhoan account = found.orElseThrow(() ->
                new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Tài khoản hoặc mật khẩu chưa chính xác."));
        if (!account.isActive()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Tài khoản này đã bị tạm khóa. Vui lòng liên hệ hỗ trợ.");
        }
        if (!passwordEncoder.matches(password, account.getPasswordHash())) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Tài khoản hoặc mật khẩu chưa chính xác.");
        }
        return createSession(account);
    }

    private String tryNormalizePhone(String raw) {
        try {
            return OtpService.normalizeVietnamesePhone(raw);
        } catch (ResponseStatusException ex) {
            return null;
        }
    }

    @Transactional
    public void logout(String authorizationHeader) {
        String token = extractBearer(authorizationHeader);
        if (token == null) return;
        String hash = sha256(token);
        sessionRepository.findById(hash).ifPresent(session -> {
            session.setRevoked(true);
            sessionRepository.save(session);
        });
        if (tokenAuthFilter != null) {
            tokenAuthFilter.invalidateTokenHash(hash);
        }
    }

    @Transactional
    public OtpService.OtpDispatchResponse requestPasswordResetOtp(String identifier) {
        TaiKhoan account = resolveAccountForPasswordReset(identifier);
        String phone = account.getPhoneNumber();
        if (phone == null || phone.isBlank()) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Tài khoản này chưa liên kết số điện thoại để nhận mã SMS OTP khôi phục mật khẩu."
            );
        }
        return otpService.issueOtp(OtpService.normalizeVietnamesePhone(phone), "RESET_PASSWORD");
    }

    @Transactional(noRollbackFor = ResponseStatusException.class)
    public PasswordResetResponse resetPasswordWithOtp(String identifier, String otpCode, String newPassword) {
        if (newPassword == null || newPassword.length() < 8) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mật khẩu mới phải có tối thiểu 8 ký tự.");
        }
        TaiKhoan account = resolveAccountForPasswordReset(identifier);
        String rawPhone = account.getPhoneNumber();
        if (rawPhone == null || rawPhone.isBlank()) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Tài khoản này chưa liên kết số điện thoại để xác thực OTP."
            );
        }
        String phone = OtpService.normalizeVietnamesePhone(rawPhone);
        otpService.verifyOtp(phone, "RESET_PASSWORD", otpCode);

        account.setPhoneVerified(true);
        account.setPasswordHash(passwordEncoder.encode(newPassword));
        accountRepository.save(account);
        revokeAccountSessions(account.getId(), null);

        return new PasswordResetResponse(
                true,
                phone,
                "Đặt lại mật khẩu thành công. Vui lòng đăng nhập lại bằng mật khẩu mới."
        );
    }

    @Transactional
    public Map<String, Object> changePassword(String authorizationHeader, String currentPassword, String newPassword) {
        String token = extractBearer(authorizationHeader);
        if (token == null || token.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Vui lòng đăng nhập để đổi mật khẩu.");
        }
        String currentHash = sha256(token);
        PhienDangNhap session = sessionRepository
                .findByTokenHashAndRevokedFalseAndExpiresAtAfter(currentHash, LocalDateTime.now())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại."));

        TaiKhoan account = accountRepository.findById(session.getAccountId())
                .filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản."));

        if (currentPassword == null || currentPassword.isEmpty() || !passwordEncoder.matches(currentPassword, account.getPasswordHash())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mật khẩu hiện tại chưa chính xác.");
        }
        if (newPassword == null || newPassword.length() < 8) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mật khẩu mới phải có tối thiểu 8 ký tự.");
        }
        if (passwordEncoder.matches(newPassword, account.getPasswordHash())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mật khẩu mới phải khác mật khẩu hiện tại.");
        }

        account.setPasswordHash(passwordEncoder.encode(newPassword));
        accountRepository.save(account);
        revokeAccountSessions(account.getId(), currentHash);

        return Map.of("changed", true, "message", "Đổi mật khẩu thành công!");
    }

    private TaiKhoan resolveAccountForPasswordReset(String identifier) {
        if (identifier == null || identifier.trim().isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vui lòng nhập số điện thoại hoặc email đã đăng ký.");
        }
        String trimmed = identifier.trim();
        Optional<TaiKhoan> found;
        if (trimmed.contains("@")) {
            found = accountRepository.findByEmailIgnoreCase(trimmed.toLowerCase());
        } else {
            String phone = tryNormalizePhone(trimmed);
            if (phone == null) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Số điện thoại Việt Nam hoặc email không hợp lệ.");
            }
            found = accountRepository.findByPhoneNumber(phone);
        }
        return found.filter(TaiKhoan::isActive)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản với thông tin đã nhập."));
    }

    private void revokeAccountSessions(java.util.UUID accountId, String keepTokenHash) {
        var sessions = sessionRepository.findByAccountIdAndRevokedFalse(accountId);
        for (PhienDangNhap s : sessions) {
            if (keepTokenHash != null && keepTokenHash.equals(s.getTokenHash())) continue;
            s.setRevoked(true);
            sessionRepository.save(s);
            if (tokenAuthFilter != null) {
                tokenAuthFilter.invalidateTokenHash(s.getTokenHash());
            }
        }
    }

    private AuthResponse createSession(TaiKhoan account) {
        byte[] bytes = new byte[32];
        secureRandom.nextBytes(bytes);
        String rawToken = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        sessionRepository.save(new PhienDangNhap(sha256(rawToken), account.getId(), LocalDateTime.now().plusHours(tokenHours)));
        return new AuthResponse(
                rawToken,
                new UserResponse(
                        account.getId().toString(),
                        account.getFullName(),
                        account.getEmail(),
                        account.getPhoneNumber(),
                        account.isPhoneVerified(),
                        MediaUrlNormalizer.toPortablePath(account.getAvatarUrl())
                )
        );
    }

    public static String extractBearer(String header) {
        if (header == null || !header.startsWith("Bearer ")) return null;
        return header.substring(7).trim();
    }

    public static String sha256(String value) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8));
            StringBuilder result = new StringBuilder();
            for (byte b : digest) result.append(String.format("%02x", b));
            return result.toString();
        } catch (Exception ex) {
            throw new IllegalStateException("Không thể xử lý token.", ex);
        }
    }

    public record AuthResponse(String accessToken, UserResponse user) { }
    public record UserResponse(String id, String fullName, String email, String phoneNumber, boolean phoneVerified, String avatarUrl) { }
    public record RegisterVerifiedResponse(boolean registered, String phone, String message) { }
    public record PasswordResetResponse(boolean reset, String phone, String message) { }
}
