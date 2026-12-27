import static java.lang.Thread.sleep;

public class JobCourt {
    public static void main(String[] args) throws InterruptedException {
        for(int i = 0; i < 10; i++) {
            System.out.println(i);
            sleep(5000);
        }
    }
}
