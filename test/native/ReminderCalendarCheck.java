import de.qtoapp.qto.ReminderScheduler;
import java.util.Calendar;
import java.util.TimeZone;

/** Host checks against the compiled Android scheduler, without a phone or extra dependencies. */
public class ReminderCalendarCheck {
    static long date(int y, int m, int d, int h, int minute) {
        Calendar c = Calendar.getInstance(); c.clear(); c.set(y, m - 1, d, h, minute); return c.getTimeInMillis();
    }
    static void check(long expected, long actual) {
        if (expected != actual) throw new AssertionError("Expected " + expected + " but got " + actual);
    }
    public static void main(String[] args) {
        TimeZone.setDefault(TimeZone.getTimeZone("Europe/Berlin"));
        ReminderScheduler s = ReminderScheduler.INSTANCE;
        check(date(2026,3,29,8,0), s.nextTriggerAtMillis(8,0,null,date(2026,3,28,9,0)));
        check(date(2026,3,30,8,0), s.nextTriggerAtMillis(8,0,null,date(2026,3,29,9,0)));
        check(date(2026,10,25,8,0), s.nextTriggerAtMillis(8,0,null,date(2026,10,24,9,0)));
        check(date(2026,10,26,8,0), s.nextTriggerAtMillis(8,0,null,date(2026,10,25,9,0)));
        check(date(2026,3,30,8,0), s.nextTriggerAtMillis(8,0,1,date(2026,3,28,9,0)));
        check(date(2026,10,26,8,0), s.nextTriggerAtMillis(8,0,1,date(2026,10,25,9,0)));
        check(date(2026,10,5,8,0), s.nextTriggerAtMillis(8,0,1,date(2026,10,4,9,0)));
        check(date(2026,10,12,8,0), s.nextTriggerAtMillis(8,0,1,date(2026,10,5,8,0)));
        System.out.println("8 Android scheduler calendar checks passed (Berlin spring/fall DST and weekly boundaries).");
    }
}
