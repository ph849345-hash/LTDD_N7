package vn.smartcook.auth.sms;

import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Cấu hình nhà cung cấp SMS OTP cho SmartCook (đọc từ application.yml / biến môi trường).
 */
@ConfigurationProperties(prefix = "smartcook.sms")
public class SmsProperties {
    private String provider = "unconfigured";
    private String apiKey = "";
    private String secretKey = "";
    private String senderId = "SmartCook";
    private boolean devPreviewEnabled = false;
    private String esmsSmsType = "2";
    private Gateway gateway = new Gateway();

    public String getProvider() { return provider; }
    public void setProvider(String provider) { this.provider = provider; }
    public String getApiKey() { return apiKey; }
    public void setApiKey(String apiKey) { this.apiKey = apiKey; }
    public String getSecretKey() { return secretKey; }
    public void setSecretKey(String secretKey) { this.secretKey = secretKey; }
    public String getSenderId() { return senderId; }
    public void setSenderId(String senderId) { this.senderId = senderId; }
    public boolean isDevPreviewEnabled() { return devPreviewEnabled; }
    public void setDevPreviewEnabled(boolean devPreviewEnabled) { this.devPreviewEnabled = devPreviewEnabled; }
    public String getEsmsSmsType() { return esmsSmsType; }
    public void setEsmsSmsType(String esmsSmsType) { this.esmsSmsType = esmsSmsType; }
    public Gateway getGateway() { return gateway; }
    public void setGateway(Gateway gateway) { this.gateway = gateway; }

    public static class Gateway {
        private String url = "";
        private String username = "";
        private String password = "";
        private String token = "";
        private Integer simNumber;

        public String getUrl() { return url; }
        public void setUrl(String url) { this.url = url; }
        public String getUsername() { return username; }
        public void setUsername(String username) { this.username = username; }
        public String getPassword() { return password; }
        public void setPassword(String password) { this.password = password; }
        public String getToken() { return token; }
        public void setToken(String token) { this.token = token; }
        public Integer getSimNumber() { return simNumber; }
        public void setSimNumber(Integer simNumber) { this.simNumber = simNumber; }
    }
}
