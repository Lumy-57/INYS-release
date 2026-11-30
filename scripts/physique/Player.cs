// Le fantôme : déplacements serrés façon Celeste.
// Coyote time, buffer de saut, saut variable, apex adouci, wall jump et dash 8 directions.
using Godot;

namespace Lumignon;

public partial class Player : CharacterBody2D
{
	[Signal] public delegate void DiedEventHandler();
	[Signal] public delegate void DashedEventHandler();
	[Signal] public delegate void JumpedEventHandler();
	[Signal] public delegate void LandedEventHandler();
	[Signal] public delegate void BonkedEventHandler();

	public const float RunSpeed = 130f;
	public const float GroundAccel = 1100f;
	public const float GroundDecel = 1400f;
	public const float AirAccel = 800f;
	public const float AirDecel = 600f;
	public const float OverspeedDecel = 300f;
	// Sur le givre, on démarre et on freine beaucoup moins vite : on glisse
	public const float IceAccel = 350f;
	public const float IceDecel = 110f;
	public const float Gravity = 950f;
	public const float ApexGravityMult = 0.5f;
	public const float ApexThreshold = 40f;
	public const float MaxFall = 260f;
	public const float FastFall = 360f;
	public const float JumpVelocity = -330f;
	public const float JumpCut = 0.45f;
	public const float CoyoteTime = 0.1f;
	public const float JumpBuffer = 0.12f;
	public const float WallSlideMax = 70f;
	public const float WallJumpX = 170f;
	public const float WallJumpY = -310f;
	public const float WallJumpLock = 0.13f;
	public const float WallCheck = 3f;
	public const float DashSpeed = 380f;
	public const float DashTime = 0.15f;
	public const float DashFreeze = 0.05f;
	public const float DashEndMult = 0.55f;
	public const int MaxDashes = 1;
	public const float UpdraftSpeed = 170f;
	public const float UpdraftAccel = 1500f;
	// Vent vers le bas, à gauche ou à droite (updraft.gd)
	public const float WindDownSpeed = 300f;
	public const float WindSideSpeed = 110f;
	public const float WindSideAccel = 900f;
	// Zéro gravité (zero_gravity.gd) : la vitesse verticale s'éteint doucement
	public const float ZeroGDrag = 200f;
	// Lancé par une plateforme rapide qui s'arrête : petit bond minimum (px/s vers le haut) pour
	// décoller d'elle quand elle allait à l'horizontale ou vers le bas, sinon le sol mangerait l'élan
	public const float FlingLift = 120f;

	// Mode Ascension : pas de dash ni de wall jump, on charge son saut au sol et on ne dirige plus
	// rien en l'air ; un mur renvoie le fantôme au lieu de l'arrêter
	public const float AscentWalk = 60f;
	public const float AscentChargeTime = 1.0f;
	public const float AscentJumpMin = -150f;
	public const float AscentJumpMax = -520f;
	// Angle du saut depuis la verticale à 100 % de visée, en degrés : la force du saut se partage
	// entre la hauteur et le côté
	public const float AscentMaxAngle = 60f;
	public const float AscentMaxFall = 400f;
	public const float AscentBounce = 0.85f;
	// Pentes : en Ascension, une pente raide (45°) n'est pas un sol, on glisse dessus jusqu'en bas
	public const float AscentFloorAngle = 30f;
	// En glissant, on prend de la vitesse le long de la pente (jusqu'à AscentSlideMax) et on la
	// garde en la quittant : le fantôme est projeté dans le prolongement de la pente
	public const float AscentSlideMax = 420f;
	// Vent de côté, en l'air seulement (au sol, on marche comme on veut)
	public const float AscentWindAccel = 140f;
	// Écrasement à l'atterrissage : à partir de 2 cases de chute, à fond vers 22 cases ; le fantôme
	// reste aplati (et immobile) d'autant plus longtemps que la chute était haute
	public const float SplatFrom = 32f;
	public const float SplatFull = 352f;
	public const float SplatHoldMin = 0.12f;
	public const float SplatHoldMax = 0.9f;

	// Taille de la boîte du fantôme, en pixels
	public static readonly Vector2 BoxSize = new(10, 14);
	// Écrasement par une plateforme mobile : le fantôme meurt dès qu'il rentre de plus de ce
	// nombre de pixels dans un solide (il ne traverse jamais un mur)
	public const float CrushDepth = 2f;

	static readonly Vector2[] WindDirs = { Vector2.Up, Vector2.Down, Vector2.Left, Vector2.Right };

	public int Facing = 1;
	public int Dashes = MaxDashes;
	public float Coyote;
	public float JumpBufferLeft;
	public float WallLock;
	public float DashTimer;
	public Vector2 DashDir = Vector2.Zero;
	public bool DashPending;
	public float Freeze;
	public bool Jumping;
	public bool WasOnFloor;
	// Vitesse de chute au moment de toucher le sol : dose la poussière d'atterrissage
	public float LandSpeed;
	public bool Dead;
	public bool Mirror;  // reflet du chapitre Miroir : gauche et droite inversées
	public bool Ascent;  // mode Ascension (main.gd)
	public bool Charging;
	public float Charge;  // 0 à 1 pendant qu'on charge le saut
	// Visée pendant la charge, de -1 (tout à gauche) à 1 (tout à droite) : la part de la charge
	// passée à tenir droite, moins celle passée à tenir gauche. Tenir un côté toute la charge, même
	// courte, donne 100 % ; la moitié du temps, 50 %
	public float Aim;
	float chargeTime;
	float aimTime;  // temps à droite moins temps à gauche, depuis le début de la charge
	// Hauteur de la dernière chute, en pixels (du plus haut point du saut jusqu'au sol)
	public float LastDrop;
	public float Splat;  // force de l'écrasement en cours, 0 à 1
	float splatTimer;
	float splatHold;
	float airTop;
	Vector2 slopeNormal;  // pente raide touchée à l'image d'avant (zéro sinon)
	// Plateforme mobile sous le fantôme (Mover.cs), sinon null
	public Mover FloorBody;
	public Vector2 FloorMotion = Vector2.Zero;  // vitesse de cette plateforme, px/s
	// Élan gardé d'une plateforme mobile quittée, jusqu'à toucher le sol ou un mur
	public Vector2 Carry = Vector2.Zero;

	// Dernière image passée dans un courant d'air, par sens : haut, bas, gauche, droite (updraft.gd)
	readonly ulong[] windFrames = new ulong[4];
	readonly float[] windPower = { 1f, 1f, 1f, 1f };  // force de ces courants (1 = normal)
	ulong zeroGFrame;  // posé par les zones de zéro gravité (zero_gravity.gd)
	float zeroGDrag = ZeroGDrag;  // freinage et recharge du dash de la dernière zone traversée
	bool zeroGRefill = true;
	float afterimageTimer;

	public Node2D Visual;
	public PointLight2D Light;
	public CpuParticles2D Trail;

	GDScript ghostVisualScript;
	Node settings;

	public override void _Ready()
	{
		ghostVisualScript = GD.Load<GDScript>("res://scripts/ghost_visual.gd");
		// Le trait de debug se voit même dans le noir (les enfants gardent leur propre éclairage)
		Material = new CanvasItemMaterial { LightMode = CanvasItemMaterial.LightModeEnum.Unshaded };
		settings = GetNodeOrNull("/root/Settings");
		var glow = GD.Load<GDScript>("res://scripts/glow.gd");

		// Pentes (scripts/slopes.gd) : on y court à vitesse constante et on reste collé en descente ;
		// 45° compte encore comme du sol
		FloorMaxAngle = Mathf.DegToRad(46f);
		FloorConstantSpeed = true;
		FloorSnapLength = 5f;
		// L'élan d'une plateforme mobile est géré à la main (AfterMove) pour qu'il dure tout le saut
		PlatformOnLeave = PlatformOnLeaveEnum.DoNothing;

		var shape = new CollisionShape2D();
		shape.Shape = new RectangleShape2D { Size = BoxSize };
		AddChild(shape);

		Visual = ghostVisualScript.New().As<Node2D>();
		Visual.Position = new Vector2(0, -1);
		AddChild(Visual);

		Light = new PointLight2D
		{
			Texture = glow.Call("make_light_texture").As<Texture2D>(),
			TextureScale = 2f,
			Energy = 1.6f,
			ShadowEnabled = true,
			ShadowFilter = Light2D.ShadowFilterEnum.Pcf5,
			ShadowFilterSmooth = 1.5f,
		};
		AddChild(Light);

		Trail = new CpuParticles2D
		{
			Amount = 16,
			Lifetime = 0.6,
			LocalCoords = false,
			EmissionShape = CpuParticles2D.EmissionShapeEnum.Rectangle,
			EmissionRectExtents = new Vector2(5, 2),
			Position = new Vector2(0, 6),
			Direction = new Vector2(0, -1),
			Spread = 30,
			Gravity = new Vector2(0, -20),
			InitialVelocityMin = 5,
			InitialVelocityMax = 15,
			ScaleAmountMin = 1,
			ScaleAmountMax = 2,
			ColorRamp = glow.Call("fade_gradient", new Color(1, 1, 1, 0.5f)).As<Gradient>(),
		};
		AddChild(Trail);
	}

	// Boîte du fantôme en coordonnées du monde : les blocs s'en servent pour ne jamais l'écraser
	public Rect2 BodyRect() => new(GlobalPosition - BoxSize * 0.5f, BoxSize);

	public override void _PhysicsProcess(double deltaD)
	{
		float delta = (float)deltaD;
		if (Dead)
			return;
		if (Freeze > 0.001f)
		{
			Freeze -= delta;
			return;
		}

		if (Ascent)
		{
			AscentProcess(delta);
			return;
		}
		FloorMaxAngle = Mathf.DegToRad(46f);

		float ix = AxisX();
		float iy = Input.GetAxis("up", "down");
		bool onFloor = IsOnFloor();
		bool zeroG = InZeroG();
		Vector2 wind = Wind();

		if (onFloor)
		{
			Coyote = CoyoteTime;
			if (DashTimer <= 0f && OnSolidGround())
				Dashes = MaxDashes;
		}
		else
			Coyote -= delta;
		// Zéro gravité : le dash revient dès qu'il est fini, même en l'air
		if (zeroG && zeroGRefill && DashTimer <= 0f)
			Dashes = MaxDashes;

		if (Input.IsActionJustPressed("jump"))
			JumpBufferLeft = JumpBuffer;
		else
			JumpBufferLeft -= delta;
		WallLock -= delta;

		if (Input.IsActionJustPressed("dash") && Dashes > 0 && DashTimer <= 0f)
		{
			StartDash(ix, iy);
			return;
		}

		if (DashTimer > 0f)
		{
			UpdateDash(delta, onFloor);
			return;
		}

		Vector2 v = Velocity;
		// Course horizontale
		if (WallLock <= 0f)
		{
			float accel;
			bool onIce = onFloor && OnIce();
			if (onIce)
				accel = ix != 0f ? IceAccel : IceDecel;
			else if (onFloor)
				accel = ix != 0f ? GroundAccel : GroundDecel;
			else
				accel = ix != 0f ? AirAccel : AirDecel;
			// Vent de côté : la vitesse visée glisse dans son sens (on avance à peine contre lui)
			float target = ix * RunSpeed + wind.X * WindSideSpeed;
			// En l'air, l'élan d'une plateforme quittée s'ajoute : on file avec elle sans pousser
			if (!onFloor)
				target += Carry.X;
			if (wind.X != 0f && ix == 0f)
				accel = WindSideAccel;
			// On garde l'élan d'un dash si on pousse dans le même sens
			if (target != 0f && Mathf.Abs(v.X) > Mathf.Abs(target) && Mathf.Sign(v.X) == Mathf.Sign(target))
				accel = onIce ? IceDecel : OverspeedDecel;
			v.X = Mathf.MoveToward(v.X, target, accel * delta);
		}
		if (ix != 0f)
			Facing = Mathf.Sign(ix);

		int wallDir = onFloor ? 0 : WallDir();

		// Gravité, avec un apex plus doux quand on maintient saut
		float g = Gravity;
		if (Mathf.Abs(v.Y) < ApexThreshold && Input.IsActionPressed("jump"))
			g *= ApexGravityMult;
		float maxFall = iy > 0f ? FastFall : MaxFall;
		if (wallDir != 0 && Mathf.Sign(ix) == wallDir && v.Y > 0f)
			maxFall = WallSlideMax;
		if (wind.Y < 0f)
		{
			// Courant d'air : on monte, sans couper le saut
			v.Y = Mathf.MoveToward(v.Y, UpdraftSpeed * wind.Y, UpdraftAccel * delta);
			Jumping = false;
		}
		else if (wind.Y > 0f)
		{
			// Vent vers le bas : il plaque le fantôme, plus vite qu'une chute
			v.Y = Mathf.MoveToward(v.Y, WindDownSpeed * wind.Y, UpdraftAccel * delta);
			Jumping = false;
		}
		else if (zeroG)
			// Zéro gravité : on flotte sur son élan, qui s'éteint doucement
			v.Y = Mathf.MoveToward(v.Y, 0f, zeroGDrag * delta);
		else
			v.Y = Mathf.MoveToward(v.Y, maxFall, g * delta);

		// Saut variable : relâcher coupe la montée
		if (Jumping && v.Y < 0f && !Input.IsActionPressed("jump"))
		{
			v.Y *= JumpCut;
			Jumping = false;
		}
		if (v.Y >= 0f)
			Jumping = false;
		Velocity = v;

		if (JumpBufferLeft > 0f)
		{
			if (Coyote > 0f)
				Jump();
			else if (wallDir != 0)
				WallJump(wallDir);
		}

		float fall = Velocity.Y;
		MoveAndSlide();
		AfterMove(fall);
	}

	// Mode Ascension. Au sol : on marche lentement, ou on maintient saut pour charger (le fantôme se
	// tasse, la charge plafonne à 1) ; il ne part qu'au relâcher, avec la force de la charge et
	// l'angle de la visée. En l'air, plus aucun contrôle. Toucher un mur renvoie dans l'autre sens.
	void AscentProcess(float delta)
	{
		FloorMaxAngle = Mathf.DegToRad(AscentFloorAngle);
		float ix = AxisX();
		bool onFloor = IsOnFloor();
		Vector2 v = Velocity;
		if (splatTimer > 0f)
		{
			// Aplati au sol : on ne bouge plus, on ne charge plus, le temps de se relever
			splatTimer -= delta;
			ix = 0f;
			Charging = false;
		}
		if (onFloor && splatTimer > 0f)
		{
			// Écrasé : on ne bouge plus, sauf sur le givre où l'on continue de glisser à plat
			v.X = OnIce() ? Mathf.MoveToward(v.X, 0f, IceDecel * delta) : 0f;
		}
		else if (onFloor)
		{
			Dashes = MaxDashes;
			if (!Charging && Input.IsActionJustPressed("jump"))
			{
				Charging = true;
				Charge = 0f;
				Aim = 0f;
				chargeTime = 0f;
				aimTime = 0f;
			}
			if (Charging)
			{
				Charge = Mathf.Min(1f, Charge + delta / AscentChargeTime);
				// Gauche et droite comptent en part de la charge : le pourcentage du temps tenu
				chargeTime += delta;
				aimTime += Mathf.Sign(ix) * delta;
				Aim = Mathf.Clamp(aimTime / chargeTime, -1f, 1f);
				// Charger cale le fantôme, même sur le givre
				v.X = 0f;
				if (Aim != 0f)
					Facing = Mathf.Sign(Aim);
				Visual.Scale = new Vector2(1f + 0.3f * Charge, 1f - 0.35f * Charge);
				// Pleine charge : le fantôme attend qu'on relâche, la visée compte jusque-là
				if (!Input.IsActionPressed("jump"))
				{
					Charging = false;
					v = AscentJumpVelocity();
					Charge = 0f;
					Aim = 0f;
					Carry = Vector2.Zero;
					Visual.Scale = new Vector2(0.7f, 1.35f);
					EmitSignal(SignalName.Jumped);
				}
			}
			else
			{
				float accel = OnIce() ? (ix != 0f ? IceAccel : IceDecel) : GroundDecel;
				v.X = Mathf.MoveToward(v.X, ix * AscentWalk, accel * delta);
				if (ix != 0f)
					Facing = Mathf.Sign(ix);
			}
		}
		else
			Charging = false;
		if (!onFloor && slopeNormal != Vector2.Zero)
		{
			// Sur une pente raide : on file le long de la pente en accélérant (la part de la
			// gravité dans son sens), collé à elle
			var down = new Vector2(-slopeNormal.Y, slopeNormal.X);
			if (down.Y < 0f)
				down = -down;
			float speed = Mathf.Max(0f, v.Dot(down)) + Gravity * down.Y * delta;
			v = down * Mathf.Min(speed, AscentSlideMax) - slopeNormal * 20f;
		}
		else if (!onFloor && InZeroG())
			// Zéro gravité : on flotte sur son élan, qui s'éteint doucement
			v.Y = Mathf.MoveToward(v.Y, 0f, zeroGDrag * delta);
		else
			v.Y = Mathf.MoveToward(v.Y, AscentMaxFall, Gravity * delta);
		if (!onFloor)
			v.X += Wind().X * AscentWindAccel * delta;
		Velocity = v;

		float fall = Velocity.Y;
		float pushX = Velocity.X;
		MoveAndSlide();
		// Pente raide touchée (ni sol ni mur) : on glissera dessus à l'image suivante. En la
		// quittant, la vitesse le long de la pente reste : le fantôme est projeté avec son élan
		slopeNormal = Vector2.Zero;
		if (!IsOnFloor())
		{
			for (int i = 0; i < GetSlideCollisionCount(); i++)
			{
				var n = GetSlideCollision(i).GetNormal();
				if (n.Y < -0.3f && Mathf.Abs(n.X) > 0.3f && Mathf.Abs(n.X) <= 0.9f)
				{
					slopeNormal = n;
					break;
				}
			}
		}
		// Rebond : le mur renvoie le fantôme, en gardant presque tout son élan
		if (!IsOnFloor() && pushX != 0f)
		{
			for (int i = 0; i < GetSlideCollisionCount(); i++)
			{
				var n = GetSlideCollision(i).GetNormal();
				if (Mathf.Abs(n.X) > 0.9f && Mathf.Sign(n.X) != Mathf.Sign(pushX))
				{
					Velocity = new Vector2(-pushX * AscentBounce, Velocity.Y);
					Facing = pushX > 0f ? -1 : 1;
					Visual.Scale = new Vector2(0.75f, 1.25f);
					EmitSignal(SignalName.Bonked);
					break;
				}
			}
		}
		if (IsOnFloor() && !WasOnFloor)
		{
			LastDrop = GlobalPosition.Y - airTop;
			Velocity = new Vector2(OnIce() ? Velocity.X : 0f, Velocity.Y);
			if (LastDrop > SplatFrom)
			{
				Splat = Mathf.Clamp((LastDrop - SplatFrom) / (SplatFull - SplatFrom), 0.15f, 1f);
				splatHold = Mathf.Lerp(SplatHoldMin, SplatHoldMax, Splat);
				splatTimer = splatHold;
			}
		}
		airTop = IsOnFloor() ? GlobalPosition.Y : Mathf.Min(airTop, GlobalPosition.Y);
		AfterMove(fall);
	}

	// Vitesse de départ du saut chargé : sa force suit la charge, son angle suit la visée
	// (tout droit à 0 %, AscentMaxAngle depuis la verticale à 100 %)
	public Vector2 AscentJumpVelocity()
	{
		float power = -Mathf.Lerp(AscentJumpMin, AscentJumpMax, Charge);
		float angle = Mathf.DegToRad(AscentMaxAngle) * Aim;
		return new Vector2(Mathf.Sin(angle), -Mathf.Cos(angle)) * power;
	}

	// Option de debug « Trajectoire du saut » : pendant la charge, un trait dans la direction du
	// saut et des points sur la courbe qu'il suivrait (sans tenir compte des murs)
	public override void _Draw()
	{
		if (!Ascent || !Charging || Dead || settings == null)
			return;
		var v = AscentJumpVelocity();
		// Guide de visée (option, activé par défaut) : trois points devant le fantôme, dans la
		// direction du saut, qui s'écartent à mesure que la charge monte
		if (settings.Get("ascent_guide").AsBool())
		{
			var dir = v.Normalized();
			for (int i = 0; i < 3; i++)
				DrawCircle(dir * (11f + (5f + 4f * Charge) * i), 1.2f - 0.2f * i, new Color(1f, 1f, 1f, 0.6f - 0.15f * i));
		}
		if (!settings.Get("debug_aim").AsBool())
			return;
		var col = new Color(1f, 0.85f, 0.3f, 0.9f);
		DrawLine(Vector2.Zero, v.Normalized() * (12f + 28f * Charge), col, 1.5f);
		var p = Vector2.Zero;
		for (int i = 0; i < 40; i++)
		{
			for (int k = 0; k < 3; k++)
			{
				v.Y = Mathf.MoveToward(v.Y, AscentMaxFall, Gravity / 60f);
				p += v / 60f;
			}
			DrawCircle(p, 1f, new Color(col, 0.7f * (1f - i / 40f)));
		}
	}

	// Appelé par un courant d'air (updraft.gd) à chaque image où le fantôme est dedans
	public void FeelWind(int dir, float force)
	{
		windFrames[dir] = Engine.GetPhysicsFrames();
		windPower[dir] = force;
	}

	// Appelé par une zone de zéro gravité (zero_gravity.gd) à chaque image où le fantôme est dedans
	public void FeelZeroGravity(float drag, bool refill)
	{
		zeroGFrame = Engine.GetPhysicsFrames();
		zeroGDrag = drag;
		zeroGRefill = refill;
	}

	static bool Recent(ulong frame) => frame > 0 && Engine.GetPhysicsFrames() - frame <= 1;

	// Somme des courants d'air où se trouve le fantôme, selon leur force (haut et bas s'annulent,
	// comme gauche et droite)
	Vector2 Wind()
	{
		var w = Vector2.Zero;
		for (int i = 0; i < 4; i++)
			if (Recent(windFrames[i]))
				w += WindDirs[i] * windPower[i];
		return w;
	}

	bool InZeroG() => Recent(zeroGFrame);

	float AxisX()
	{
		float x = Input.GetAxis("left", "right");
		return Mirror ? -x : x;
	}

	void UpdateDash(float delta, bool onFloor)
	{
		// Comme dans Celeste, la direction est lue à la fin du gel : on peut la corriger au dernier moment
		if (DashPending)
		{
			DashPending = false;
			var dir = new Vector2(AxisX(), Input.GetAxis("up", "down"));
			if (dir != Vector2.Zero)
				DashDir = dir.Normalized();
		}
		DashTimer -= delta;
		Velocity = DashDir * DashSpeed;
		afterimageTimer -= delta;
		if (afterimageTimer <= 0f)
		{
			afterimageTimer = 0.03f;
			SpawnAfterimage();
		}
		// Sauter pendant un dash au sol garde la vitesse (petit "hyper")
		if (JumpBufferLeft > 0f && onFloor)
		{
			DashTimer = 0f;
			Jump();
		}
		else if (DashTimer <= 0f)
			Velocity *= DashEndMult;
		float fall = Velocity.Y;
		MoveAndSlide();
		AfterMove(fall);
	}

	void StartDash(float ix, float iy)
	{
		Carry = Vector2.Zero;
		var dir = new Vector2(ix, iy);
		if (dir == Vector2.Zero)
			dir = new Vector2(Facing, 0);
		DashDir = dir.Normalized();
		DashPending = true;
		Dashes -= 1;
		DashTimer = DashTime;
		Freeze = DashFreeze;
		Velocity = Vector2.Zero;
		Jumping = false;
		afterimageTimer = 0f;
		Visual.Scale = Mathf.Abs(DashDir.X) > Mathf.Abs(DashDir.Y) ? new Vector2(1.3f, 0.75f) : new Vector2(0.75f, 1.3f);
		EmitSignal(SignalName.Dashed);
	}

	void Jump()
	{
		Velocity = new Vector2(Velocity.X, JumpVelocity);
		JumpBufferLeft = 0f;
		Coyote = 0f;
		Jumping = true;
		Visual.Scale = new Vector2(0.7f, 1.35f);
		EmitSignal(SignalName.Jumped);
	}

	void WallJump(int wallDir)
	{
		Carry = Vector2.Zero;
		Velocity = new Vector2(-wallDir * WallJumpX, WallJumpY);
		WallLock = WallJumpLock;
		Facing = -wallDir;
		JumpBufferLeft = 0f;
		Jumping = true;
		Visual.Scale = new Vector2(0.7f, 1.35f);
		EmitSignal(SignalName.Jumped);
	}

	// Seule une paroi verticale compte comme mur : une pente ne se grimpe pas en wall jump
	int WallDir()
	{
		foreach (int d in new[] { 1, -1 })
		{
			var hit = MoveAndCollide(new Vector2(WallCheck * d, 0), testOnly: true);
			if (hit != null && Mathf.Abs(hit.GetNormal().X) > 0.9f)
				return d;
		}
		return 0;
	}

	// Le fantôme brille tant que son dash est disponible (blocs de lumière et d'ombre)
	public bool Glowing() => Dead || Dashes > 0;

	// Rend le dash (cristaux, option dash infini) ; vrai s'il manquait
	public bool RefillDash()
	{
		if (Dashes >= MaxDashes)
			return false;
		Dashes = MaxDashes;
		return true;
	}

	// Vrai si au moins une partie du sol touché n'est pas un bloc d'ombre :
	// l'ombre porte le fantôme mais ne recharge pas son dash.
	bool OnSolidGround()
	{
		for (int i = 0; i < GetSlideCollisionCount(); i++)
		{
			var c = GetSlideCollision(i);
			if (c.GetNormal().Y < -0.7f && c.GetCollider() is Node other && !other.IsInGroup("shadow"))
				return true;
		}
		return false;
	}

	// Vrai si le fantôme se tient sur du givre (corps du groupe « ice », main.gd)
	bool OnIce()
	{
		for (int i = 0; i < GetSlideCollisionCount(); i++)
		{
			var c = GetSlideCollision(i);
			if (c.GetNormal().Y < -0.7f && c.GetCollider() is Node other && other.IsInGroup("ice"))
				return true;
		}
		return false;
	}

	void AfterMove(float fall)
	{
		if (Crushed())
		{
			Die();
			if (Dead)
				return;
		}
		bool onFloor = IsOnFloor();
		// Plateforme mobile : sur elle, on retient sa vitesse ; en la quittant (saut, chute), on la
		// garde. Vers le haut, elle s'ajoute aussi au saut.
		Mover body = null;
		if (onFloor)
		{
			for (int i = 0; i < GetSlideCollisionCount(); i++)
			{
				var c = GetSlideCollision(i);
				if (c.GetNormal().Y < -0.7f && c.GetCollider() is Mover m)
				{
					body = m;
					break;
				}
			}
		}
		if (FloorBody != null && body == null && !onFloor)
		{
			Carry = new Vector2(FloorMotion.X, 0f);
			var v = Velocity;
			v.X += FloorMotion.X;
			if (FloorMotion.Y < 0f)
				v.Y += FloorMotion.Y;
			Velocity = v;
		}
		FloorBody = body;
		FloorMotion = body?.Motion ?? Vector2.Zero;
		if (onFloor || IsOnWall())
			Carry = Vector2.Zero;
		if (onFloor && !WasOnFloor)
		{
			LandSpeed = fall;
			Visual.Scale = new Vector2(1.35f, 0.7f);
			EmitSignal(SignalName.Landed);
		}
		WasOnFloor = onFloor;
	}

	// Vrai si une plateforme mobile (Mover.cs) coince le fantôme contre un solide : poussé par elle,
	// il ne peut plus s'écarter et se retrouve enfoncé dans un mur, un plafond, un sol ou une autre
	// plateforme. Sans ça, le moteur le ferait ressortir de l'autre côté du mur.
	bool Crushed()
	{
		var space = GetWorld2D().DirectSpaceState;
		var exclude = new Godot.Collections.Array<Rid> { GetRid() };
		// Une plateforme mobile doit le toucher : seul ce qui bouge peut l'écraser
		if (!Hits(space, BoxSize + new Vector2(2f, 2f), exclude, true))
			return false;
		// … et il est enfoncé dans un solide, au-delà du jeu laissé aux pentes et aux coins
		return Hits(space, BoxSize - new Vector2(CrushDepth, CrushDepth) * 2f, exclude, false);
	}

	// Un solide recoupe-t-il une boîte de cette taille centrée sur le fantôme ? Les passerelles
	// (traversables par dessous) ne comptent pas ; moverOnly ne cherche que les plateformes mobiles.
	bool Hits(PhysicsDirectSpaceState2D space, Vector2 size, Godot.Collections.Array<Rid> exclude, bool moverOnly)
	{
		var query = new PhysicsShapeQueryParameters2D
		{
			Shape = new RectangleShape2D { Size = size },
			Transform = new Transform2D(0f, GlobalPosition),
			CollisionMask = CollisionMask,
			CollideWithAreas = false,
			Exclude = exclude,
		};
		foreach (var hit in space.IntersectShape(query, 8))
		{
			if (hit["collider"].AsGodotObject() is not CollisionObject2D body)
				continue;
			if (moverOnly)
			{
				if (body is Mover)
					return true;
				continue;
			}
			uint owner = body.ShapeFindOwner(hit["shape"].AsInt32());
			if (!body.IsShapeOwnerOneWayCollisionEnabled(owner))
				return true;
		}
		return false;
	}

	void SpawnAfterimage()
	{
		var ghost = ghostVisualScript.New().As<Node2D>();
		ghost.Set("animated", false);
		ghost.Set("facing", Facing);
		ghost.Set("tint", new Color(1, 1, 1, 0.5f));
		ghost.Scale = Visual.Scale;
		GetParent().AddChild(ghost);
		ghost.GlobalPosition = Visual.GlobalPosition;
		var tw = ghost.CreateTween();
		tw.TweenProperty(ghost, "modulate:a", 0.0, 0.25);
		tw.TweenCallback(Callable.From(ghost.QueueFree));
	}

	public override void _Process(double deltaD)
	{
		float delta = (float)deltaD;
		Visual.Scale = Visual.Scale.Lerp(Vector2.One, 1f - Mathf.Exp(-14f * delta));
		if (Ascent)
			QueueRedraw();
		// Sur une pente, la boîte du fantôme ne touche que par un coin : on descend le dessin
		// d'autant pour qu'il pose bien sur le biais
		float sink = 0f;
		if (IsOnFloor() && !Dead)
		{
			var n = GetFloorNormal();
			if (Mathf.Abs(n.Y) > 0.1f)
				sink = 5f * Mathf.Abs(n.X / n.Y);
		}
		var pos = Visual.Position;
		if (splatTimer > 0f && !Dead)
		{
			// Écrasé au sol : très large et très plat, collé au sol, avec un frisson au début ;
			// il ne se regonfle que dans le dernier tiers de l'immobilité
			float left = splatTimer / splatHold;
			float a = Splat * Mathf.Min(1f, left * 3f);
			float wobble = Mathf.Sin((1f - left) * 40f) * 0.06f * Splat * left;
			var squash = new Vector2(1f + 1.1f * a + wobble, Mathf.Max(0.15f, 1f - 0.8f * a - wobble));
			Visual.Scale = squash;
			pos.Y = -1f + sink + 7f * (1f - squash.Y);
		}
		else
		{
			if (Splat > 0f)
			{
				// Il se relève d'un coup, un peu étiré
				Visual.Scale = new Vector2(0.8f, 1.25f);
				Splat = 0f;
			}
			pos.Y = Mathf.Lerp(pos.Y, -1f + sink, 1f - Mathf.Exp(-25f * delta));
		}
		Visual.Position = pos;
		Visual.Set("facing", Facing);
		// En chargeant, le fantôme regarde où il va sauter et se penche de ce côté
		Visual.Set("aim", Ascent && Charging ? AscentJumpVelocity().Normalized() : Vector2.Zero);
		float lean = Ascent && Charging ? Aim * 0.3f : 0f;
		Visual.Rotation = Mathf.Lerp(Visual.Rotation, lean, 1f - Mathf.Exp(-18f * delta));
		Visual.Set("gaze", Velocity / 180f);
		float idle = Visual.Get("idle").AsSingle();
		// Le moindre geste réveille le fantôme (même sans bouger : charger un saut, appuyer contre un mur)
		bool still = Velocity.Length() < 1f && !Dead && !Charging && splatTimer <= 0f && !AnyInput();
		Visual.Set("idle", still ? idle + delta : 0f);
		// Le fantôme pâlit quand son dash est épuisé : la lumière en dit autant
		bool hasDash = Dashes > 0 || DashTimer > 0f;
		float targetEnergy = hasDash ? 1.6f : 0.8f;
		Light.Energy = Mathf.Lerp(Light.Energy, targetEnergy, 1f - Mathf.Exp(-10f * delta));
		Visual.Set("tint", hasDash ? Colors.White : new Color(0.55f, 0.55f, 0.55f));
	}

	static readonly string[] WakeActions = { "left", "right", "up", "down", "jump", "dash" };

	static bool AnyInput()
	{
		foreach (var action in WakeActions)
			if (Input.IsActionPressed(action))
				return true;
		return false;
	}

	public void Die()
	{
		if (Dead || (settings != null && settings.Get("invincible").AsBool()))
			return;
		Dead = true;
		Carry = Vector2.Zero;
		FloorBody = null;
		Velocity = Vector2.Zero;
		Visual.Visible = false;
		Light.Visible = false;
		Trail.Emitting = false;
		EmitSignal(SignalName.Died);
	}

	// Propulsion par un ressort : rend le dash et annule le dash en cours
	public void Launch(Vector2 v)
	{
		Carry = Vector2.Zero;
		FloorBody = null;
		Velocity = v;
		Dashes = MaxDashes;
		DashTimer = 0f;
		Freeze = 0f;
		Coyote = 0f;
		JumpBufferLeft = 0f;
		Jumping = false;
		Visual.Scale = new Vector2(0.65f, 1.4f);
	}

	// Lancé par une plateforme mobile rapide qui s'arrête net (Mover.cs) : le fantôme garde sa
	// vitesse et file avec, comme s'il l'avait quittée en pleine course. Le dash n'est pas rendu.
	public void Fling(Vector2 v)
	{
		if (Dead || DashTimer > 0f)
			return;
		v.Y = Mathf.Min(v.Y, -FlingLift);
		Velocity = v;
		Carry = new Vector2(v.X, 0f);
		FloorBody = null;
		FloorMotion = Vector2.Zero;
		Jumping = false;
		Charging = false;
		Charge = 0f;
		Aim = 0f;
		Visual.Scale = new Vector2(0.75f, 1.3f);
	}

	public void Respawn(Vector2 pos)
	{
		Carry = Vector2.Zero;
		FloorBody = null;
		GlobalPosition = pos;
		Velocity = Vector2.Zero;
		Dead = false;
		Dashes = MaxDashes;
		DashTimer = 0f;
		Freeze = 0f;
		JumpBufferLeft = 0f;
		Coyote = 0f;
		WallLock = 0f;
		Jumping = false;
		Charging = false;
		Charge = 0f;
		Aim = 0f;
		slopeNormal = Vector2.Zero;
		LastDrop = 0f;
		Splat = 0f;
		splatTimer = 0f;
		airTop = pos.Y;
		Visual.Visible = true;
		Visual.Scale = new Vector2(0.6f, 1.4f);
		Light.Visible = true;
		Trail.Emitting = true;
	}
}
