class Repas:

	def __init__(self, mangeur: str, nourriture: str):
		self.mangeur = mangeur
		self.nourriture = nourriture
	
	def manger(self):
		print(self.mangeur, " mange ", self.nourriture)
