package vn.smartcook.common;

import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

@Component
@ConfigurationProperties(prefix = "smartcook.ai")
public class AiProperties {
    private boolean enabled = false;
    private String providerUrl = "https://generativelanguage.googleapis.com/v1beta/interactions";
    private String apiKey = "";
    private String model = "gemini-3.5-flash-lite";
    private String imageModel = "gemini-2.5-flash-image";
    private boolean imageGenerationEnabled = true;

    public boolean isEnabled() {
        return enabled;
    }

    public void setEnabled(boolean enabled) {
        this.enabled = enabled;
    }

    public String getProviderUrl() {
        return providerUrl;
    }

    public void setProviderUrl(String providerUrl) {
        this.providerUrl = providerUrl;
    }

    public String getApiKey() {
        return apiKey;
    }

    public void setApiKey(String apiKey) {
        this.apiKey = apiKey;
    }

    public String getModel() {
        return model;
    }

    public void setModel(String model) {
        this.model = model;
    }

    public String getImageModel() {
        return imageModel;
    }

    public void setImageModel(String imageModel) {
        this.imageModel = imageModel;
    }

    public boolean isImageGenerationEnabled() {
        return imageGenerationEnabled;
    }

    public void setImageGenerationEnabled(boolean imageGenerationEnabled) {
        this.imageGenerationEnabled = imageGenerationEnabled;
    }

    public boolean isReady() {
        return enabled && apiKey != null && !apiKey.isBlank();
    }
}
