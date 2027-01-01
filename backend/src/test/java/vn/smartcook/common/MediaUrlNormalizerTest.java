package vn.smartcook.common;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;

class MediaUrlNormalizerTest {

    @Test
    void stripsTemporaryHostsFromInternalMediaRoutes() {
        assertEquals(
                "/api/community/media/1705583b.png",
                MediaUrlNormalizer.toPortablePath("http://localhost:8081/api/community/media/1705583b.png")
        );
        assertEquals(
                "/api/community/media/c8af1886.jpg",
                MediaUrlNormalizer.toPortablePath("http://127.0.0.1:8081/api/community/media/c8af1886.jpg")
        );
        assertEquals(
                "/api/community/media/photo.jpg",
                MediaUrlNormalizer.toPortablePath("https://abc-123.ngrok-free.app/api/community/media/photo.jpg")
        );
        assertEquals(
                "/api/recipes/images/pho.jpg",
                MediaUrlNormalizer.toPortablePath("http://192.168.1.44:8081/api/recipes/images/pho.jpg")
        );
        assertEquals(
                "/api/fridge/images/ca-chua.jpg",
                MediaUrlNormalizer.toPortablePath("api/fridge/images/ca-chua.jpg")
        );
    }

    @Test
    void keepsAssetsAndExternalHttpsUrlsUnchanged() {
        assertEquals(
                "assets/images/avatars/chef_minh_anh.jpg",
                MediaUrlNormalizer.toPortablePath("assets/images/avatars/chef_minh_anh.jpg")
        );
        assertEquals(
                "https://images.unsplash.com/photo-1504674900247-0877df9cc836",
                MediaUrlNormalizer.toPortablePath("https://images.unsplash.com/photo-1504674900247-0877df9cc836")
        );
        assertNull(MediaUrlNormalizer.toPortablePath("   "));
        assertNull(MediaUrlNormalizer.toPortablePath(null));
    }

    @Test
    void normalizesPipeSeparatedImageLists() {
        assertEquals(
                "/api/community/media/a.jpg|/api/community/media/b.png|https://cdn.example.com/x.jpg",
                MediaUrlNormalizer.normalizePipeSeparatedPaths(
                        "http://localhost:8081/api/community/media/a.jpg|https://tunnel.ngrok-free.dev/api/community/media/b.png|https://cdn.example.com/x.jpg"
                )
        );
    }
}
