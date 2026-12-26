import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.adawatar.arabicmatch.Arabic;
import com.adawatar.arabicmatch.Match;
import com.adawatar.arabicmatch.MatchOptions;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import org.junit.jupiter.api.Test;

/** نتأكد إن الاستخدام من جافا سهل */
class JavaUsageTest {
    static class City {
        final int id;
        final String name;

        City(int id, String name) {
            this.id = id;
            this.name = name;
        }

        String getName() {
            return name;
        }
    }

    private final List<String> cities = Arrays.asList("الرياض", "جدة", "مكة المكرمة");

    @Test
    void basics() {
        assertEquals("احمد", Arabic.normalize("أَحْمَد"));
        assertTrue(Arabic.isMatch("مكه", "مكة"));
        assertFalse(Arabic.isMatch("محمد", "محمود", MatchOptions.NAMES));
        assertEquals("الرياض", Arabic.findBest("الرايض", cities).getValue());
        assertNull(Arabic.findBest("لندن", cities));
        assertEquals(1, Arabic.search("جده", cities).size());
        assertEquals("<mark>جدة</mark>", Arabic.highlightHtml("جدة", "جده"));
        assertEquals("", Arabic.normalize(null));
    }

    @Test
    void objects() {
        List<City> list = Arrays.asList(new City(1, "الرياض"), new City(2, "جدة"));
        Match<City> best = Arabic.findBest("جده", list, new MatchOptions(), City::getName);
        assertEquals(2, best.getItem().id);
        assertEquals(2, Arabic.findBest("عروس البحر", list, new MatchOptions(),
                c -> c.id == 2 ? Collections.singletonList("عروس البحر") : Collections.<String>emptyList(),
                City::getName).getItem().id);
    }
}
