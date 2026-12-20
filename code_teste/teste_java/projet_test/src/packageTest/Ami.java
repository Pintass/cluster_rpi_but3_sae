package packageTest;

public class Ami {
	private String nom;
	private String prenom;

	public Ami(String pNom, String pPrenom) {
		this.nom = pNom;
		this.prenom = pPrenom;
	}

	public String getNom() {
		return this.nom;
	}

	public String getPrenom() {
		return this.prenom;
	}
}
