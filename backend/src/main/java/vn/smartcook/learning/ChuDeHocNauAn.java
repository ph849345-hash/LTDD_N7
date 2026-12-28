package vn.smartcook.learning;

import jakarta.persistence.*;
import org.hibernate.annotations.BatchSize;
import org.hibernate.annotations.Fetch;
import org.hibernate.annotations.FetchMode;
import java.util.*;

@Entity
@Table(name = "chu_de_hoc_nau_an")
public class ChuDeHocNauAn {
    @Id
    private UUID id;

    @Column(name = "ma_chu_de", nullable = false, unique = true, length = 50)
    private String code;

    @Column(name = "ten_chu_de", nullable = false, length = 150)
    private String title;

    @Column(name = "mo_ta", nullable = false, length = 500)
    private String description;

    @Column(name = "cap_do", nullable = false, length = 40)
    private String difficultyLevel;

    @Column(name = "loai_truy_cap", nullable = false, length = 20)
    private String accessType; // FREE | CONDITION | VIP

    @Column(name = "dieu_kien_loai", length = 40)
    private String conditionType;

    @Column(name = "dieu_kien_gia_tri", nullable = false)
    private int conditionValue = 0;

    @Column(name = "chu_de_tien_quyet", length = 50)
    private String prerequisiteTopicCode;

    @Column(name = "thu_tu", nullable = false)
    private int sortOrder = 0;

    @Column(name = "bieu_tuong", nullable = false, length = 40)
    private String iconName = "book";

    @OneToMany(mappedBy = "topic", fetch = FetchType.EAGER)
    @Fetch(FetchMode.SUBSELECT)
    @BatchSize(size = 32)
    @OrderBy("sortOrder ASC")
    private List<BaiHocNauAn> lessons = new ArrayList<>();

    public UUID getId() { return id; }
    public String getCode() { return code; }
    public String getTitle() { return title; }
    public String getDescription() { return description; }
    public String getDifficultyLevel() { return difficultyLevel; }
    public String getAccessType() { return accessType; }
    public String getConditionType() { return conditionType; }
    public int getConditionValue() { return conditionValue; }
    public String getPrerequisiteTopicCode() { return prerequisiteTopicCode; }
    public int getSortOrder() { return sortOrder; }
    public String getIconName() { return iconName; }
    public List<BaiHocNauAn> getLessons() { return lessons; }
}
