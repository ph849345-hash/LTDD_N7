package vn.smartcook.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class AuthService {
    private final TaiKhoanRepository accountRepository;
    private final PhienDangNhapRepository sessionRepository;
    private final OtpService otpService;
    private final BCryptPasswordEncoder passwordEncoder = new BCryptPasswordEncoder(12);
    private final SecureRandom secureRandom = new SecureRandom();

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
                        account.getAvatarUrl()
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
}
