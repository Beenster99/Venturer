"""The coaster, armed: a trap for submarines. Both guns stand behind the walls that coaster.py builds as hinged parts (cover_...); world/ships/ship_view.gd drops them."""
from warship import *
Warship.decoy = True
from coaster import S
if __name__ == '__main__': S.build(int(os.environ.get('AO', 2048)))
