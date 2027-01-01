extends SceneTree

# Compare combat revisions without calendar, recruitment or research RNG.
# Use -- <number of maps> [profile prefix]. Each row uses identical map seeds.
const Battle = preload("res://battle.gd")
const Loadout = preload("res://loadout.gd")
const REGIONS = ["canal","ruins","pass","citadel"]
const ATTRS = ["근력","민첩","지구력","회복력","정밀","균형","방어","기동","판단","집중","협동","의지","마력량","제어","감응","신앙"]
const VETS = ["shield","bow","staff","axe"]
# rank, weapon mastery, average attribute, equipment (0 beginner, 1 weapon skills,
# 2 support/control), veteran present, exam
const CASES = {
	"entry": [1,10,9,0,true,false],
	"rush2": [2,10,9,0,true,false],
	"mid2": [2,24,11,1,true,false],
	"mid3": [3,24,11,1,true,false],
	"late3": [3,40,13,1,true,false],
	"plan3": [3,40,13,2,true,false],
	"exam1": [1,15,10,1,false,true],
	"exam2": [2,22,11,1,false,true],
	"exam3": [3,30,12,1,false,true],
	"exam4": [4,38,13,1,false,true],
	"plan4": [4,38,13,2,false,true]
}
var skills = {}
var timeouts = 0

func team(data, i):
	var group = []
	var builds = [["shield","bash","intercept","bulwark"],["sword","cleave","jab","overhead"],["bow","rain","snipe","venom"]]
	var prepared = [["shield","bash","aegis","intercept"],["sword","nova","cleave","jab"],["bow","mend","rain","chain"]]
	for j in (4 if data[4] else 3):
		var veteran = j==3
		var spec = (prepared if data[3]==2 else builds)[j] if not veteran else [VETS[i%4]]+Loadout.VETERANS[VETS[i%4]].slice(1)
		var stats = {}
		for attr in ATTRS:
			stats[attr] = 15 if veteran else data[2]
		var moves = spec.slice(1,2) if not veteran and data[3]==0 else spec.slice(1)
		var passive = ["guard","pursuit","medic"][j] if not veteran else Loadout.VETERANS[spec[0]][0]
		if data[3]==2 and not veteran: passive=["vengeance","enchant","overflow"][j]
		var tactic = "adaptive" if data[3]!=2 else ["hold","adaptive","kite","adaptive"][j]
		group.append({"id":"u%d"%j,"name":"수강생","weapon":spec[0],"stats":stats,"mastery":30 if veteran else data[1],
			"skills":moves.map(func(id): return skills[id]),"veteran":veteran,"tactic":tactic,"passive":passive})
	return group

func _initialize():
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://skills.json")):
		skills[s.id]=s
	var args=OS.get_cmdline_user_args()
	var n=clampi(int(args[0]),1,256) if args else 12
	for key in CASES:
		if args.size()>1 and not key.begins_with(args[1]): continue
		var data=CASES[key]
		var wins=0
		var losses=0
		var wiped=0
		var remaining=0.0
		var seconds=0
		for i in n:
			var sim=Battle.new()
			var area=REGIONS[data[0]-1] if data[5] else REGIONS[(i+int(i/4.0))%4]
			sim.setup(905+i*137,team(data,i),area,data[0],not data[5] or data[0]==4,data[5])
			while not sim.finished:
				sim.step()
			wins+=int(sim.success)
			seconds+=sim.tick
			timeouts+=int(sim.tick>=sim.limit)
			for u in sim._allies:
				if not u.veteran:
					losses+=int(u.hp<=0)
					remaining+=float(u.hp)/u.max_hp
			wiped+=int(not sim.success and sim.metrics.cleared<sim.packs.size()-1)
		print("%-8s wins=%d/%d student_down=%d/%d avg_hp=%.0f%% early_losses=%d avg_s=%.1f"%[key,wins,n,losses,3*n,remaining*100/(3*n),wiped,seconds*0.1/n])
	print("Timeouts: ",timeouts)
	quit(1 if timeouts else 0)
