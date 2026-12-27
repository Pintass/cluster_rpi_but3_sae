package packageTest;

public class Main {
	public static void main(String[] args) {
		Ami ami = new Ami("Francillette", "Mostha");
		System.out.println("Mon ami est " + ami.getPrenom() + " " + ami.getNom());
	}
}
