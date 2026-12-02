package vn.smartcook.auth.sms;

public interface SmsProvider {
    SmsSendResult sendOtp(String phoneNumber, String otpCode, int expiryMinutes);
}
