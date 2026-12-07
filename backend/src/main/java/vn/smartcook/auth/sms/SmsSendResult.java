package vn.smartcook.auth.sms;

public record SmsSendResult(
        boolean deliveredToCarrier,
        String deliveryMode,
        String providerName,
        String message,
        String devOtpPreview,
        String providerMessageId,
        String deliveryStatus
) {
    public SmsSendResult(
            boolean deliveredToCarrier,
            String deliveryMode,
            String providerName,
            String message,
            String devOtpPreview
    ) {
        this(deliveredToCarrier, deliveryMode, providerName, message, devOtpPreview, null, null);
    }
}
