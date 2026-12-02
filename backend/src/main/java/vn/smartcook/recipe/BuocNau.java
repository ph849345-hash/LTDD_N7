package vn.smartcook.recipe;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import java.util.UUID;

@Entity
@Table(name = "buoc_nau")
public class BuocNau {
    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "cong_thuc_id", nullable = false)
    @JsonIgnore
    private CongThuc recipe;

    @Column(name = "so_thu_tu", nullable = false)
    private int stepNumber;

    @Column(name = "tieu_de", length = 200)
    private String title;

    @Column(name = "noi_dung", nullable = false, length = 2000)
    private String content;

    @Column(name = "phut_thuc_hien", nullable = false)
    private int minutes = 5;

    @PrePersist
    void onCreate() {
        if (id == null) id = UUID.randomUUID();
    }

    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }
    public CongThuc getRecipe() { return recipe; }
    public void setRecipe(CongThuc recipe) { this.recipe = recipe; }
    public int getStepNumber() { return stepNumber; }
    public void setStepNumber(int stepNumber) { this.stepNumber = stepNumber; }
    public String getTitle() { return title; }
    public void setTitle(String title) { this.title = title; }
    public String getContent() { return content; }
    public void setContent(String content) { this.content = content; }
    public int getMinutes() { return minutes; }
    public void setMinutes(int minutes) { this.minutes = minutes; }
}
