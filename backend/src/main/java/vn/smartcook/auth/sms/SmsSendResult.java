package vn.smartcook.auth.sms;

public record SmsSendResult(
        boolean deliveredToCarrier,
        String deliveryMode,
        String providerName,
        String message,
        String devOtpPreview
) { }
