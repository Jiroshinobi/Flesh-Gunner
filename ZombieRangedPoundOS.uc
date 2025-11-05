class ZombieRangedPoundOS extends KFMonsterOS;

var		bool 				bFireAtWill,		bMinigunning;
var		float 				LastCGTime;
var		vector 				TraceHitPos;
var		Emitter				mTracer,			mMuzzleFlash;
var		int 				MGFireCounter;
var		bool 				bClientMiniGunning;
var		float   			MGLostSightTimeout;
var()	float   			MGDamage;
var()	float    			MGAccuracy;
var()	float    			MGFireRate;
var()	int     			MGFireBurst;
var()   float   			BurnDamageScale;
var()   float   			MGFireInterval;
var 	bool 				bDisableIncendiaryRounds;
var 	bool 				bDisableIncendiaryResistance;
var() 	class <DamageType> 	MGDamageType;
var 			bool    					bCharging;
var 			bool 						bHasRaged;
var 			int							FKickDamage;    
var 			float						KickMeleeDamageRange;
var(Sounds)     sound						KickAttackHitSound; 
var 			float 						KickDamageForce;
var 			sound 						MoanAttackList[12];
var 			sound 						MoanVoiceList[4];
var 			bool 						bCanTalk;
var 			bool 						bBlocking;
var 			bool 						bServerBlock;
var 			bool 						bClientBlock;
var 			bool 						bBlockedHS;
var 			float 						BlockDmgMul;
var 			float 						BlockFireDmgMul;
var 			float 						BlockMeleeDmgMul;
var 			float 						BlockAddScale;
var 			float 						HeadShotgunDmgMul;
var 			float 						HeadBulletDmgMul;

replication
{
    reliable if( Role==ROLE_Authority )
        TraceHitPos, bMinigunning, bCharging, bCanTalk, bServerBlock;
}

simulated Function PostNetBeginPlay()
{
    EnableChannelNotify ( 1,1);
    EnableChannelNotify ( 2,1);
	AnimBlendParams(1, 1.0, 0.0,, SpineBone1);
    super.PostNetBeginPlay();
    TraceHitPos = vect(0,0,0);
    bNetNotify 	= true;	
}

simulated function SetBurningBehavior()
{
    if( Role == Role_Authority && IsInState('RunningState') )
    {
        super.SetBurningBehavior();
        GotoState('');
    }
    super.SetBurningBehavior();
}
function bool FlipOver()
{
    if (Role == ROLE_Authority && bServerBlock)
        ServerLowerBlock();
        
    if( Physics==PHYS_Falling )		SetPhysics(PHYS_Walking);

    bShotAnim 		= true;
    GoToState('');
    SetAnimAction('RangedKnockDown');
    HandleWaitForAnim('RangedKnockDown');
    Acceleration 	= vect(0, 0, 0);
    Velocity.X 		= 0;
    Velocity.Y 		= 0;
    KFMonsterController(Controller).Focus = none;
    KFMonsterController(Controller).FocalPoint = KFMonsterController(Controller).LastSeenPos;
    Controller.GoToState('WaitForAnim');
    KFMonsterController(Controller).bUseFreezeHack = true;
    return true;
}
function StartCharging()
{
    if (Role == ROLE_Authority && bServerBlock)
        ServerLowerBlock();
        
    GoToState('');
    SetAnimAction('PoundRage2');
    HandleWaitForAnim('PoundRage2');
    Acceleration 									= vect(0,0,0);
    Velocity.X 										= 0;
    Velocity.Y 										= 0;
    bShotAnim 										= true;
    Controller.GoToState('WaitForAnim');
    KFMonsterController(Controller).bUseFreezeHack 	= true;
    bHasRaged 										= true;
}
simulated function PostBeginPlay()
{
    if( Role < ROLE_Authority ) return;

    if (Level.Game != none)
    {
        if( Level.Game.GameDifficulty < 2.0 )
        {
            BurnDamageScale 	= default.BurnDamageScale * 2.0;
            MGFireInterval 		= default.MGFireInterval * 1.25;
            MGDamage 			= default.MGDamage * 0.5;
            MGAccuracy 			= default.MGAccuracy * 1.25;
            MGFireBurst 		= default.MGFireBurst * 0.7;
            MGFireRate 			= default.MGFireRate * 1.5;
        }
        else if( Level.Game.GameDifficulty < 4.0 )
        {
            BurnDamageScale 	= default.BurnDamageScale * 1.0;
            MGFireInterval 		= default.MGFireInterval * 1;
            MGDamage 			= default.MGDamage * 1.0;
            MGAccuracy 			= default.MGAccuracy * 1.0;
            MGFireBurst 		= default.MGFireBurst * 1.0;
            MGFireRate 			= default.MGFireRate * 1.0;
        }
        else if( Level.Game.GameDifficulty < 5.0 )
        {
            BurnDamageScale 	= default.BurnDamageScale * 0.75;
            MGFireInterval 		= default.MGFireInterval * 0.75;
            MGDamage 			= default.MGDamage * 1.0;
            MGAccuracy 			= default.MGAccuracy * 0.9;
            MGFireBurst 		= default.MGFireBurst * 1.33;
            MGFireRate 			= default.MGFireRate * 0.833333;
        } else {
            BurnDamageScale 	= default.BurnDamageScale * 0.5;
            MGFireInterval 		= default.MGFireInterval * 0.6;
            MGDamage 			= default.MGDamage * 1.0;
            MGAccuracy 			= default.MGAccuracy * 0.80;
            MGFireBurst 		= default.MGFireBurst * 1.67;
            MGFireRate 			= default.MGFireRate * 0.68;
        }
    }
    if(bDisableIncendiaryRounds)
        MGDamageType			= class'ZombieMeleeDamage';
    super.PostBeginPlay();
}

simulated function bool HitCanInterruptAction()
{
    if( bShotAnim ) return false;
    return true;
}

simulated function Destroyed()
{
    AnimBlendParams(2, 0.0);
    
    if( mTracer!=none )
        mTracer.Destroy();
    if( mMuzzleFlash!=none )
        mMuzzleFlash.Destroy();
    super.Destroyed();
}

function ServerRaiseBlock()
{
    bServerBlock = true;
    SetAnimAction('BlockIn');
}
function ServerLowerBlock()
{
    local name Sequence;
    local float Frame, Rate;

    if (!bServerBlock)
        return;

    bServerBlock = false;
    GetAnimParams(2, Sequence, Frame, Rate);
    
    if (Sequence == 'FleshGunner_BlockLoop' || Sequence == 'FleshGunner_BlockIn')
    {
        AnimStopLooping(2);
        AnimBlendParams(2, 0.0, 0.5, 0.8);
        PlayAnim('FleshGunner_BlockOut', 1.2, 0.8, 2);
    }
}
function RangedAttack(Actor A)
{
    local float Dist;
    local float HeightDiff;	
    local int   i;
    local float volMod;	
    
    Dist       = VSize(A.Location - Location);
    HeightDiff = Abs(A.Location.Z - Location.Z);	

    if ( bShotAnim || Physics == PHYS_Swimming ) return;  

    else if ( Dist < (MeleeRange + CollisionRadius + A.CollisionRadius) && CanAttack(A) )
    {
        if (Role == ROLE_Authority && bServerBlock)
            ServerLowerBlock();
            
        bShotAnim      = true;
        CurrentDamType = ZombieDamType;
        
        if (HeightDiff <= 40 && FRand() < 0.40 && Dist <= 85)
        {
            KickAnim();
        }
        else if(FRand() < 0.60)
		{
			MeleeDamage = Max( (DifficultyDamageModifer() * default.MeleeDamage * 1.25), 1 );
			SetAnimAction(MeleeAnims[2]);
		}
		else	HuskAttack3Anim();
    }  
    else if ( !bWaitForAnim && !bShotAnim && !bDecapitated && LastCGTime < Level.TimeSeconds )
    {
        if (Role == ROLE_Authority && bServerBlock)
            ServerLowerBlock();
            
        LastCGTime = Level.TimeSeconds + MGFireInterval + (FRand() * 2.0);

        if ( FRand() < 0.60 )
        {
            StopTalking();
            
            for (i = 0; i < 3; i++)
            {
                volMod = 1.0 + (i * 0.35);
                PlaySound(MoanVoiceList[Rand(4)], SLOT_Talk, 255 * TransientSoundVolume, false, 500 * TransientSoundRadius, SoundPitch / 64.0, true);
            }
        }        
        bShotAnim      = true;
        Acceleration   = vect(0,0,0);
        SetAnimAction('RangedPreFireMG');
        HandleWaitForAnim('RangedPreFireMG');
		
		if (bHasRaged)
		{	
			MGFireCounter  = MGFireBurst + 15;
			MGAccuracy     = MGAccuracy  - 0.04;
		}	
		else
			MGFireCounter  = MGFireBurst;
        GoToState('FireChaingun');
    }	
}
function KickAnim()
{
    if( Controller != none)
        Controller.bPreparingMove = true;
    
    bShotAnim 			= true;
    Acceleration 		= vect(0, 0, 0);
    Velocity.X 			= 0;
    Velocity.Y 			= 0;    
    MeleeDamage 		= Max( (DifficultyDamageModifer() * default.MeleeDamage * 1.40), 1 );
    
	SetAnimAction('MaleKick');
	Controller.GoToState('WaitForAnim');

    KFMonsterController(Controller).bUseFreezeHack = true; 
}

function HuskAttack3Anim()
{
    if( Controller != none)
        Controller.bPreparingMove = true;
    
    bShotAnim 			= true;
    Acceleration 		= vect(0, 0, 0);
    Velocity.X 			= 0;
    Velocity.Y 			= 0;    
    MeleeDamage 		= Max( (DifficultyDamageModifer() * default.MeleeDamage * 1.20), 1 );
    
    SetAnimAction('Husk_Attack3');
    Controller.GoToState('WaitForAnim');
	
    KFMonsterController(Controller).bUseFreezeHack = true; 
}

state RunningState
{
    simulated function float GetOriginalGroundSpeed()
    {
        return 3.0 * OriginalGroundSpeed;
    }
    simulated function SetZappedBehavior()
    {
        Global.SetZappedBehavior();
        GoToState('');
    }
    function bool CanSpeedAdjust() { return false; }

    function BeginState()
    {
        if( bZapped )
            GoToState('');
        else
        {
            SetGroundSpeed(OriginalGroundSpeed * 3.0);
            bCharging 				= true;
            if( Level.NetMode      != NM_DedicatedServer )
                PostNetReceive();

            OnlineHeadshotOffset.Z 	= 51;
            OnlineHeadshotOffset.X 	= 38;
            OnlineHeadshotOffset.Y 	= -5;
            NetUpdateTime 			= Level.TimeSeconds - 1;
        }
    }
    function EndState()
    {
        if( !bZapped )	SetGroundSpeed(GetOriginalGroundSpeed());
        bCharging 				= false;
        if( Level.NetMode	   != NM_DedicatedServer )
            PostNetReceive();
        OnlineHeadshotOffset 	= default.OnlineHeadshotOffset;
    }
    function RemoveHead()
    {
        GoToState('');
        Global.RemoveHead();
    }

    function Tick( float Delta )
    {
        if( Role == ROLE_Authority && bShotAnim)
        {
            if( LookTarget!=None )
            {
                Acceleration = 10000 * Normal(LookTarget.Location - Location);
            }
        }
        global.Tick(Delta);
    }
}

simulated function AddTraceHitFX( vector HitPos )
{
    local vector Start,SpawnVel,SpawnDir;
    local float hitDist;

    PlaySound(sound'HoH_ZedPack_Delta.MinigunFire',SLOT_Misc,2,,1400,0.9+FRand()*0.2);
    Start 		= GetBoneCoords('FireBone').Origin;
    if( mTracer == none )
        mTracer = Spawn(class'KFMod.KFNewTracer',,,Start);
    else mTracer.SetLocation(Start);
	
    if( mMuzzleFlash == none )
    {
        mMuzzleFlash = Spawn(class'NewMinigunMFlashOS');
        AttachToBone(mMuzzleFlash, 'FireBone');
    }
    else mMuzzleFlash.SpawnParticle(1);
    hitDist 		 = VSize(HitPos - Start) - 50.f;

    if( hitDist > 10 )
    {
        SpawnDir 	 								 = Normal(HitPos - Start);
        SpawnVel 	 								 = SpawnDir * 10000.f;
        mTracer.Emitters[0].StartVelocityRange.X.Min = SpawnVel.X;
        mTracer.Emitters[0].StartVelocityRange.X.Max = SpawnVel.X;
        mTracer.Emitters[0].StartVelocityRange.Y.Min = SpawnVel.Y;
        mTracer.Emitters[0].StartVelocityRange.Y.Max = SpawnVel.Y;
        mTracer.Emitters[0].StartVelocityRange.Z.Min = SpawnVel.Z;
        mTracer.Emitters[0].StartVelocityRange.Z.Max = SpawnVel.Z;
        mTracer.Emitters[0].LifetimeRange.Min 		 = hitDist / 10000.f;
        mTracer.Emitters[0].LifetimeRange.Max 		 = mTracer.Emitters[0].LifetimeRange.Min;
        mTracer.SpawnParticle(1);
    }
    Instigator 		= self;

    if( HitPos     != vect(0,0,0) )		Spawn(class'ROBulletHitEffect',,, HitPos, Rotator(Normal(HitPos - Start)));
}
simulated function AnimEnd( int Channel )
{
    local name  Sequence;
    local float Frame, Rate;

    GetAnimParams(Channel, Sequence, Frame, Rate);

    if (Channel == 2)
    {
        if (Sequence == 'FleshGunner_BlockIn')
        {
            if (bServerBlock || (Level.NetMode == NM_Client && bClientBlock))
            {
                AnimBlendParams(2, 1.0, 0.0, 0.0, SpineBone1);
                LoopAnim('FleshGunner_BlockLoop', 1.0, 0.0, 2);
            }
            else
            {
                AnimBlendParams(2, 0.0);
            }
            return;
        }
        else if (Sequence == 'FleshGunner_BlockOut')
        {
            AnimBlendParams(2, 0.0);
            return;
        }
        else if (Sequence == 'FleshGunner_BlockLoop')
        {
            return;
        }
    }

    if( Level.NetMode==NM_Client && bMinigunning && Channel == 0)
    {
        if( Sequence != 'RangedPreFireMG' && Sequence != 'RangedFireMG' && Sequence != 'RangedFireMGEnd')
        {
            super.AnimEnd(Channel);
            return;
        }
        PlayAnim('RangedFireMG');
        bWaitForAnim 	= true;
        bShotAnim 		= true;
        IdleTime 		= Level.TimeSeconds;
        return;
    }
    
    super.AnimEnd(Channel);
}
state FireChaingun
{
    simulated function bool HitCanInterruptAction()
    {
        return false;
    }
    function RangedAttack(Actor A)
    {
        Controller.Target = A;
        Controller.Focus  = A;
    }
    function BeginState()
    {
        bFireAtWill 	   = false;
        Acceleration 	   = vect(0,0,0);
        Velocity.X         = 0;
        Velocity.Y         = 0;
        MGLostSightTimeout = 0.0;
        bMinigunning 	   = true;
    }
    function AnimEnd( int Channel )
    {
        if( MGFireCounter <= 0 )
        {
            bShotAnim 	   = true;
            Acceleration   = vect(0,0,0);
            SetAnimAction('RangedFireMGEnd');
            HandleWaitForAnim('RangedFireMGEnd');
            GoToState('');
        }
        else
        {
            if ( Controller.Enemy != none )
            {
                if ( Controller.LineOfSightTo(Controller.Enemy) && FastTrace(GetBoneCoords('FireBone').Origin,Controller.Enemy.Location))
                {
                    MGLostSightTimeout 		= 0.0;
                    Controller.Focus		= Controller.Enemy;
                    Controller.FocalPoint 	= Controller.Enemy.Location;
                } else {
                    MGLostSightTimeout 		= Level.TimeSeconds + (0.25 + FRand() * 0.35);
                    Controller.Focus 		= none;
                }
                Controller.Target 			= Controller.Enemy;
            }
            else
            {
                MGLostSightTimeout 			= Level.TimeSeconds + (0.25 + FRand() * 0.35);
                Controller.Focus 			= none;
            }
            
            if (FRand() < 0.03 && Controller.Enemy != none && PlayerController(Controller.Enemy.Controller) != none)
                PlayerController(Controller.Enemy.Controller).Speech('AUTO', 9, "");
                
            bFireAtWill 					= true;
            bShotAnim 						= true;
            Acceleration 					= vect(0,0,0);
            SetAnimAction('RangedFireMG');
            bWaitForAnim 					= true;
        }
    }
    function EndState()
    {
        TraceHitPos   = vect(0,0,0);
        bMinigunning  = false;
        bCanTalk      = true;
        AmbientSound  = default.AmbientSound;
        SoundVolume   = default.SoundVolume;
        SoundRadius   = default.SoundRadius;
        MGFireCounter = 0;
        if (bHasRaged)
        {
            MGAccuracy = MGAccuracy + 0.04;
        }       
        LastCGTime   = Level.TimeSeconds + MGFireInterval + (FRand() * 2.0);
    }
    function FireMGShot()
    {
        local vector 	Start,End,HL,HN,Dir;
        local rotator 	R;
        local Actor 	A;
        local KFPawn 	KFP;
        local float 	Dist;

        KFP 	= KFPawn(Controller.Target);
        Dist 	= VSize(Controller.Target.Location-Location);

        MGFireCounter--;

        Start 	= GetBoneCoords('FireBone').Origin;
        if( Controller.Focus!=none )
            R 	= rotator(Controller.Focus.Location-Start);
        else R 	= rotator(Controller.FocalPoint-Start);
        if( NeedToTurnFor(R) )
            R 	= Rotation;
        Dir 	= Normal(vector(R)+VRand()*MGAccuracy);
        End 	= Start + Dir * 10000;
        bBlockHitPointTraces = false;
        A 		= Trace(HL,HN,End,Start,true);
        bBlockHitPointTraces = true;

        if( A==none )	return;
        TraceHitPos = HL;
        if( Level.NetMode!=NM_DedicatedServer )		AddTraceHitFX(HL);

        if( A!=Level && ( A == KFPawn(A) || A == KFGlassMover(A) || A == KFDoorMover(A)) )
        {
            if(KFPlayerReplicationInfo(KFP.PlayerReplicationInfo).ClientVeteranSkill != class'KFVetBerserker')
                A.TakeDamage(MGDamage, self, HL, Dir * 500, MGDamageType);
            else
                A.TakeDamage((MGDamage + 1), self, HL, Dir * 500, MGDamageType);
        }
        else return;
    }
    
    function bool NeedToTurnFor( rotator targ )
    {
        local int YawErr;

        targ.Yaw = DesiredRotation.Yaw & 65535;
        YawErr   = (targ.Yaw - (Rotation.Yaw & 65535)) & 65535;
        if(YawErr < 2000)
            return false;
        if(YawErr > 64535)
            return false;
        return true;
    }
    
Begin:
    While( true )
    {
        Acceleration = vect(0,0,0);

        if( MGLostSightTimeout > 0 && Level.TimeSeconds > MGLostSightTimeout )
        {
            MGFireCounter = 0;
        }
        
        if( MGFireCounter <= 0 )
        {
            bShotAnim 	   = true;
            Acceleration   = vect(0,0,0);
            SetAnimAction('RangedFireMGEnd');
            HandleWaitForAnim('RangedFireMGEnd');
            GoToState('');
        }
        
        if( bFireAtWill )	FireMGShot();
        Sleep(MGFireRate);
    }
}
simulated function PostNetReceive()
{
    local name Sequence;
    local float Frame, Rate;
    
    if (bCharging)
        MovementAnims[0]  = 'PoundRun';
    else if(!(bCrispified && bBurnified))
        MovementAnims[0]  = default.MovementAnims[0];	
	
    if( bClientMiniGunning != bMinigunning )
    {
        bClientMiniGunning = bMinigunning;
        if( bMinigunning )
        {
            IdleHeavyAnim  = 'RangedFireMG';
            IdleRifleAnim  = 'RangedFireMG';
            IdleCrouchAnim = 'RangedFireMG';
            IdleWeaponAnim = 'RangedFireMG';
            IdleRestAnim   = 'RangedFireMG';
        }
        else
        {
            IdleHeavyAnim  = 'RangedIdle';
            IdleRifleAnim  = 'RangedIdle';
            IdleCrouchAnim = 'RangedIdle';
            IdleWeaponAnim = 'RangedIdle';
            IdleRestAnim   = 'RangedIdle';
        }
    }
    
    if (bClientBlock != bServerBlock)
    {
        bClientBlock = bServerBlock;
        GetAnimParams(2, Sequence, Frame, Rate);
        
        if (bClientBlock)
        {
            if (Sequence != 'FleshGunner_BlockLoop' && Sequence != 'FleshGunner_BlockIn')
            {
                AnimBlendParams(2, 1.0, 0.0, 0.5, SpineBone1);
                PlayAnim('FleshGunner_BlockIn', 1.0, 1.0, 2);
            }
        }
        else
        {
            if (Sequence == 'FleshGunner_BlockLoop' || Sequence == 'FleshGunner_BlockIn')
            {
                AnimStopLooping(2);
                AnimBlendParams(2, 0.0, 0.5, 0.8);
                PlayAnim('FleshGunner_BlockOut', 1.2, 0.8, 2);
            }
        }
    }
    
    if( TraceHitPos       != vect(0,0,0) )
    {
        AddTraceHitFX(TraceHitPos);
        TraceHitPos        = vect(0,0,0);
    }
}
simulated function int DoAnimAction( name AnimName )
{
    if(AnimName == 'PoundAttack1' || AnimName == 'FleshGunner_Pummel' || AnimName == 'RangedHitF')
    {
        AnimBlendParams(1, 1.0, 0.0,, 'Bip01 Spine1');
        PlayAnim(AnimName,, 0.0, 1);
        return 1;
    }
    else if (AnimName == 'Husk_Attack3')
    {		
		PlayAnim('Husk_Attack3', 1.0, 0.05, 0);	
    }		
    else if (AnimName == 'MaleKick')
    {
        PlayAnim('MaleKick', 3.0, 0.05, 0);	
    }
    else if (AnimName == 'PoundRage2')
    {
        AnimBlendParams(1, 1.0, 0.0,, 'Bip01 Spine1');
        PlayAnim(AnimName,, 0.1, 1);
        return 1;
    }
    else if (AnimName == 'FleshGunner_BlockIn')
    {
        AnimBlendParams(2, 1.0, 0.0, 0.5, SpineBone1);
        PlayAnim('FleshGunner_BlockIn', 1.0, 1.0, 2);
        return 2;
    }
    else if (AnimName == 'FleshGunner_BlockLoop')
    {
        AnimBlendParams(2, 1.0, 0.0, 0.0, SpineBone1);
        LoopAnim('FleshGunner_BlockLoop', 1.0, 0.0, 2);
        return 2;
    }
    else if (AnimName == 'FleshGunner_BlockOut')
    {
        AnimBlendParams(2, 0.0, 0.5, 0.8, SpineBone1);
        PlayAnim('FleshGunner_BlockOut', 1.2, 0.8, 2);
        return 2;
    }
    
    return super.DoAnimAction(AnimName);
}

simulated event SetAnimAction(name NewAction)
{
    local int meleeAnimIndex;

    if(NewAction == '' ) return;
	
    if(NewAction == 'Claw')
    {
        meleeAnimIndex   = Rand(2);
        NewAction 		 = MeleeAnims[meleeAnimIndex];
        CurrentDamtype   = ZombieDamType;
    }
    else if(NewAction == 'BlockIn')
    {
        NewAction = 'FleshGunner_BlockIn';
    }
    else if(NewAction == 'BlockOut')
    {
        NewAction = 'FleshGunner_BlockOut';
    }
    
	ExpectingChannel     = DoAnimAction(NewAction);

    if( AnimNeedsWait(NewAction) )
    {
        bWaitForAnim     = true;
    }
    if( Level.NetMode   != NM_Client )
    {
        AnimAction       = NewAction;
        bResetAnimAct    = true;
        ResetAnimActTime = Level.TimeSeconds + 0.3;
    }
}

simulated function HandleWaitForAnim( name NewAnim )
{
    local float RageAnimDur;

    Controller.GoToState('WaitForAnim');
    RageAnimDur 		 = GetAnimDuration(NewAnim);
    ControllerRangedPoundOS(Controller).SetWaitForAnimTimout(RageAnimDur,NewAnim);
}

simulated function bool AnimNeedsWait(name TestAnim)
{
    if( TestAnim == 'RangedFireMG' || TestAnim == 'RangedPreFireMG' 	|| TestAnim == 'RangedFireMGEnd' 	|| TestAnim == 'RangedKnockDown' || TestAnim == 'PoundRage2' || 
		TestAnim == 'PoundAttack1' || TestAnim == 'FleshGunner_Pummel' 	|| TestAnim == 'MaleKick' 			|| TestAnim == 'Husk_Attack3')	return true;
 
	return false;
}

function bool IsHeadShot(vector HitLoc, vector Ray, float AdditionalScale)
{
    local float D;
    local bool bIsBlocking;
    local bool bHeadShot;
    local name Sequence;
    local float Frame, Rate;

    bBlockedHS = false;
    
    GetAnimParams(2, Sequence, Frame, Rate);
    bIsBlocking = bServerBlock && Sequence == 'FleshGunner_BlockLoop' && !IsTweening(2);
    
    if ( bIsBlocking ) 
    {
        AdditionalScale = AdditionalScale + BlockAddScale;
    }
    else 
    {
        AdditionalScale = AdditionalScale + 1.0;
    }

    bHeadShot = Super.IsHeadShot(HitLoc, Ray, AdditionalScale);

    if ( bHeadShot && bIsBlocking ) 
    {
        D = vector(Rotation) dot Ray;
        if (-D > 0.20) 
        {
            bBlockedHS = true;
            bHeadShot = false;
        }
    }

    return bHeadShot;
}

function TakeDamage(int Damage, Pawn InstigatedBy, vector HitLocation, vector Momentum, class<DamageType> DamageType, optional int HitIndex)
{
    local bool PrevShotAnim;
    local bool PrevWaitForAnim;
    local Controller C;
    local bool bIsHeadShot;
    local class<KFWeaponDamageType> KFDamType;

    KFDamType = class<KFWeaponDamageType>(DamageType);

    if (KFDamType != none && KFDamType.default.bCheckForHeadShots) 
    {
        bIsHeadShot = IsHeadShot(HitLocation, normal(Momentum), 1.0);

        if (!bIsHeadShot && bBlockedHS)
        {
            if (class<KFProjectileWeaponDamageType>(DamageType) != none)
            {
                PlaySound(class'MetalHitEmitter'.default.ImpactSounds[rand(3)], SLOT_None, 2.0,, 500.0);
            }
            else if (class<DamTypeChainsaw>(DamageType) != none)
            {
                PlaySound(Sound'KF_ChainsawSnd.Chainsaw_Impact_Metal', SLOT_None, 2.0,, 500.0);
            }
            else if (class<DamTypeMelee>(DamageType) != none)
            {
                PlaySound(Sound'KF_KnifeSnd.Knife_HitMetal', SLOT_None, 2.0,, 500.0);
            }

            if ( KFDamType.default.bDealBurningDamage && !KFDamType.default.bIsPowerWeapon )
                Damage = Damage * BlockFireDmgMul;
            else
                Damage = Damage * BlockDmgMul;
        }
        else if ( bServerBlock && class<DamTypeMelee>(DamageType) != none )
        {
            Damage = Damage * BlockMeleeDmgMul;
        }
        else if ( bIsHeadShot ) 
        {
            if ( KFDamType.default.bIsPowerWeapon )
                Damage = Damage * HeadShotgunDmgMul;
            else if ( !KFDamType.default.bSniperWeapon && !KFDamType.default.bIsMeleeDamage )
                Damage = Damage * HeadBulletDmgMul;
        }
    }

    if ((DamageType == class'DamTypeBurned' || DamageType == class'DamTypeFlamethrower') && !bDisableIncendiaryResistance)
    {
        Damage = Damage * BurnDamageScale;
    }

    if (!bShotAnim && !bDecapitated)
    {
        if (float(Health) / HealthMax < 0.5)
        {
            GoToState('RunningState');
            if (!bHasRaged)
                StartCharging();
        }
    }
    
    if (bMinigunning && (AnimAction == 'RangedPreFireMG' || AnimAction == 'RangedFireMG' || AnimAction == 'RangedFireMGEnd'))
    {
        PrevShotAnim 		= bShotAnim;
        PrevWaitForAnim 	= bWaitForAnim;
        bShotAnim 			= true;
        bWaitForAnim 		= true;
    }
    
    super.TakeDamage(Damage, InstigatedBy, HitLocation, Momentum, DamageType, HitIndex);

    if (Health <= 0)
    {
        if (InstigatedBy   != None)
            C 				= InstigatedBy.Controller;
        else
            C 				= None;

        Died(C, DamageType, HitLocation);
        return;
    }
    
    if (bMinigunning && (AnimAction == 'RangedPreFireMG' || AnimAction == 'RangedFireMG' || AnimAction == 'RangedFireMGEnd'))
    {
        bShotAnim 			= PrevShotAnim;
        bWaitForAnim 		= PrevWaitForAnim;
    }
}

function OldPlayHit(float Damage, Pawn InstigatedBy, vector HitLocation, class<DamageType> damageType, vector Momentum, optional int HitIndex)
{
    if(bMinigunning || IsInState('FireChaingun')) return;
    
    super.OldPlayHit(Damage, InstigatedBy, HitLocation, damageType, Momentum, HitIndex);
}

simulated function Tick(float DeltaTime)
{
    local float Dist;
    local Actor A;
    local vector FireBoneLocation;
    local bool bHasLineOfSight;
    
    super.Tick(DeltaTime);
    
    if(bHasRaged)
    {
        Intelligence = BRAINS_Mammal;
    }
    else
    {
        if(Controller != None && Controller.Target != None)
        {
            A = Controller.Target;
            Dist = VSize(A.Location - Location);
            
            if(Dist <= 500)	
                Intelligence = BRAINS_Mammal;
            else
                Intelligence = BRAINS_Retarded;
        }
        else
        {
            Intelligence = BRAINS_Retarded;
        }
    }
    
    if (Role == ROLE_Authority)
    {
        if (bShotAnim)
        {
            if (LookTarget != none && Level.Game.GameDifficulty >= 2.0)
                Acceleration = AccelRate * Normal(LookTarget.Location - Location);
        }

        if (Role == ROLE_Authority && !bServerBlock && !bShotAnim && !bDecapitated && !bMinigunning)
        {
            if (Controller != none && Controller.Target != none)
            {
                FireBoneLocation = GetBoneCoords('FireBone').Origin;
                bHasLineOfSight = FastTrace(FireBoneLocation, Controller.Target.Location);
                
                if (bHasLineOfSight)
                {
                    ServerRaiseBlock();
                }
            }
        }
    }
}

function KickDamageTarget()
{
    local vector 		PushDir, EnhancedPushDir, TargetDir;
    local KFHumanPawn 	P;
    local Actor 		OldTarget;
    local int 			ActualKickDamage;
    local float 		DistanceSq, MaxAttackRangeSq;

    ActualKickDamage 	= Max(DifficultyDamageModifer() * FKickDamage, 1);

	PlaySound(KickAttackHitSound, SLOT_Pain, 255 * TransientSoundVolume, false, 400 * TransientSoundRadius, SoundPitch / 64.0, true);

    if(Controller      != none && Controller.Target != none)
        PushDir 		= Normal(Controller.Target.Location - Location) * Abs(KickDamageForce);
    else
        PushDir 		= Abs(KickDamageForce) * vector(Rotation);

    EnhancedPushDir 	= PushDir * 9.5;
    EnhancedPushDir.Z 	= EnhancedPushDir.Z + (VSize(PushDir) * 0.95);
    MaxAttackRangeSq 	= Square(KickMeleeDamageRange);
    OldTarget 			= Controller.Target;

    foreach DynamicActors(class'KFHumanPawn', P)
    {
        DistanceSq 		= VSizeSquared(P.Location - Location);
        TargetDir 		= P.Location - Location;

        if(DistanceSq  <= MaxAttackRangeSq && FastTrace(P.Location, Location))
        {
            if(TargetDir dot vector(Rotation) > 0.0)
            {
                Controller.Target 	= P;
                P.TakeDamage(ActualKickDamage, self, P.Location, EnhancedPushDir, class'KFMod.ZombieMeleeDamage');
            }
        }
    }    
    Controller.Target = OldTarget;
}

function ZombieMoan()
{
    local int i;
    local float volMod;

    if (bCanTalk && !bShotAnim)
    {
        PlaySound(none, SLOT_Talk);
        
        for (i = 0; i < 3; i++)
        {
            volMod = 1.0 + (i * 0.35);
            PlaySound(MoanAttackList[Rand(12)], SLOT_Talk, 255 * TransientSoundVolume, false, 500 * TransientSoundRadius, SoundPitch / 64.0, true);
        }
    }
}

function StopTalking()
{
    PlaySound(none, SLOT_Talk);
    PlaySound(none, SLOT_Misc);
    bCanTalk = false;
}

simulated function Sound_Struggle()
{
	if (Role < ROLE_Authority || Level.NetMode == NM_Standalone || Level.NetMode == NM_ListenServer)
	{	
		PlaySound(Sound'HoH_ZedPack_Delta.Shared.Zombie_Claw',SLOT_Misc,255*TransientSoundVolume,false,300*TransientSoundRadius,SoundPitch / 64.0,True);				
	}
}

function PlayHit(float Damage, Pawn InstigatedBy, vector HitLocation, class<DamageType> damageType, vector Momentum, optional int HitIdx)
{
    local Actor A;
    
    if (bBlockedHS)
        A = Spawn(class'BlockHitEmitter', InstigatedBy,, HitLocation, rotator(Normal(HitLocation - Location)));
    else
        Super.PlayHit(Damage, InstigatedBy, HitLocation, damageType, Momentum, HitIdx);
}

static simulated function PreCacheMaterials(LevelInfo myLevel)
{
    myLevel.AddPrecacheMaterial(Shader'HoH_ZedPack_Delta.Fleshpound.PoundBitsShader');
    myLevel.AddPrecacheMaterial(Texture'HoH_ZedPack_Delta.GunPound.AutoTurretGunTex');
    myLevel.AddPrecacheMaterial(Texture'HoH_ZedPack_Delta.GunPound.GunPoundSkin');
}

defaultproperties
{
	bCanTalk=true
	BlockDmgMul=0.100000
	BlockFireDmgMul=1.000000
	BlockMeleeDmgMul=0.500000
	BlockAddScale=2.500000
	HeadShotgunDmgMul=0.500000
	HeadBulletDmgMul=1.250000
	
	MoanAttackList(0)=Sound'FleshGunner_Talk1'
	MoanAttackList(1)=Sound'FleshGunner_Talk2'
	MoanAttackList(2)=Sound'FleshGunner_Talk3'
	MoanAttackList(3)=Sound'FleshGunner_Talk4'
	MoanAttackList(4)=Sound'FleshGunner_Talk5'
	MoanAttackList(5)=Sound'FleshGunner_Talk6'
	MoanAttackList(6)=Sound'FleshGunner_Talk7'
	MoanAttackList(7)=Sound'FleshGunner_Talk8'
	MoanAttackList(8)=Sound'FleshGunner_Talk9'
	MoanAttackList(9)=Sound'FleshGunner_Talk10'
	MoanAttackList(10)=Sound'FleshGunner_Talk11'
	MoanAttackList(11)=Sound'FleshGunner_Talk12'
	
	MoanVoiceList(0)=Sound'FleshGunner_Attack1'
	MoanVoiceList(1)=Sound'FleshGunner_Attack2'
	MoanVoiceList(2)=Sound'FleshGunner_Attack3'
	MoanVoiceList(3)=Sound'FleshGunner_Attack4'	
	
    KickDamageForce=-75000
	FKickDamage=45
	KickMeleeDamageRange=85	
	KickAttackHitSound=Sound'HoH_ZedPack_Delta.Shared.Zombie_Kick'		
	
    Mesh=SkeletalMesh'HoH_ZedPack_Delta.Rangedpound'
    Skins(0)=Shader'HoH_ZedPack_Delta.Fleshpound.PoundBitsShader'
    Skins(1)=Texture'HoH_ZedPack_Delta.GunPound.AutoTurretGunTex'
    Skins(2)=Texture'HoH_ZedPack_Delta.GunPound.GunPoundSkin'

    AmbientSound=none
    JumpSound=Sound'HoH_ZedPack_Delta.Shared.Male_ZombieJump'

    HitSound(0)=Sound'HoH_ZedPack_Delta.Shared.Male_ZombiePain'
    DeathSound(0)=Sound'HoH_ZedPack_Delta.Shared.Male_ZombieDeath'

    ZombieFlag=1

    bFatAss=true
    Mass=400.000000
    RotationRate=(Yaw=45000,Roll=0)
    bUseExtendedCollision=true

    ScoringValue=17
    GroundSpeed=115.0
    WaterSpeed=102.000000
    Health=10000
    HealthMax=10000
    PlayerCountHealthScale=0.10
    PlayerNumHeadHealthScale=0.05
    HeadHealth=4000
    MeleeDamage=30
    JumpZ=320.000000
    bHarpoonToHeadStuns=true
    bHarpoonToBodyStuns=false
    BleedOutDuration=6.0
    MeleeRange=35.0
    damageForce=70000
    Intelligence=BRAINS_Retarded
    BurnDamageScale=0.25
    MotionDetectorThreat=1.0
    ZapThreshold=0.75
    MGFireInterval=5.5
    MGDamage=4.0
    MGAccuracy=0.04
    MGFireRate=0.06
    MGFireBurst=25

    bCannibal=false
    MenuName="Delta - Flesh Gunner"

    IdleHeavyAnim="RangedIdle"
    IdleRifleAnim="RangedIdle"
    IdleCrouchAnim="RangedIdle"
    IdleWeaponAnim="RangedIdle"
    IdleRestAnim="RangedIdle"

    MovementAnims(0)="RangedWalkF"
    MovementAnims(1)="RangedWalkF"
    MovementAnims(2)="RangedWalkF"
    MovementAnims(3)="RangedWalkF"
    WalkAnims(0)="RangedWalkF"
    WalkAnims(1)="RangedWalkF"
    WalkAnims(2)="RangedWalkF"
    WalkAnims(3)="RangedWalkF"
    BurningWalkFAnims(0)="RangedWalkF"
    BurningWalkFAnims(1)="RangedWalkF"
    BurningWalkFAnims(2)="RangedWalkF"
    BurningWalkAnims(0)="RangedWalkF"
    BurningWalkAnims(1)="RangedWalkF"
    BurningWalkAnims(2)="RangedWalkF"

    AirAnims(0)="RangedJumpInAir"
    AirAnims(1)="RangedJumpInAir"
    AirAnims(2)="RangedJumpInAir"
    AirAnims(3)="RangedJumpInAir"
    TakeoffAnims(0)="RangedJumpTakeOff"
    TakeoffAnims(1)="RangedJumpTakeOff"
    TakeoffAnims(2)="RangedJumpTakeOff"
    TakeoffAnims(3)="RangedJumpTakeOff"
    LandAnims(0)="RangedJumpLanded"
    LandAnims(1)="RangedJumpLanded"
    LandAnims(2)="RangedJumpLanded"
    LandAnims(3)="RangedJumpLanded"

    KFRagdollName="FleshPoundRag"

    MeleeAnims(0)="PoundAttack1"
    MeleeAnims(2)="FleshGunner_Pummel"

    bCanDistanceAttackDoors=false

    HeadHeight=11.0
    HeadRadius=8.75
    ColOffset=(Z=65)
    ColRadius=27
    ColHeight=25
    PrePivot=(Z=0)

    OnlineHeadshotScale=1.2
    OnlineHeadshotOffset=(X=5,Y=7,Z=71)
    MGDamageType=class'DamTypeBurned'
    ControllerClass=class'ControllerRangedPoundOS'
    RagImpactSounds(0)=Sound'HoH_ZedPack_Delta.Shared.Breakbone_Heavy01'
    RagImpactSounds(1)=Sound'HoH_ZedPack_Delta.Shared.Breakbone_Heavy02'
    RagImpactSounds(2)=Sound'HoH_ZedPack_Delta.Shared.Breakbone_Heavy03'
	RagImpactSounds(3)=Sound'HoH_ZedPack_Delta.Shared.Breakbone_Heavy04'		
	ZedFlag=ZF_Largue
}			