require "DAMN_MechOverlay";
--
--##########63Type2Van##########
--
DAMN.MechOverlay:addParts({
    ["Base.63Type2Van"] = "63Type2Van_",
    ["Base.63Type2VanMilitary"] = "63Type2Van_",
    ["Base.63Type2VanApocalypse"] = "63Type2Van_",
    ["Base.63Type2VanHippie"] = "63Type2Van_",
}, {
    Battery = {img="battery", x=228,y=482,x2=269,y2=512},
    --
    HeadlightLeft = {img="headlight_left", x=83,y=141,x2=104,y2=157},
    HeadlightRight = {img="headlight_right", x=178,y=141,x2=200,y2=157};
    --
    SuspensionFrontLeft = {img="suspension_front_left", x=14,y=163,x2=55,y2=200},
    SuspensionFrontRight = {img="suspension_front_right", x=228,y=162,x2=270,y2=200},
    SuspensionRearLeft = {img="suspension_rear_left", x=14,y=375,x2=55,y2=411},
    SuspensionRearRight = {img="suspension_rear_right", x=228,y=375,x2=270,y2=411},
    --
    BrakeFrontLeft = {img="brake_front_left", x=14,y=200,x2=55,y2=238},
    BrakeFrontRight = {img="brake_front_right", x=228,y=200,x2=270,y2=238},
    BrakeRearLeft = {img="brake_rear_left", x=14,y=411,x2=55,y2=450},
    BrakeRearRight = {img="brake_rear_right", x=228,y=411,x2=270,y2=450},
    --
    TireFrontLeft = {img="wheel_front_left", x=69,y=200,x2=74,y2=246},
    TireFrontRight = {img="wheel_front_right", x=209,y=200,x2=213,y2=246},
    TireRearLeft = {img="wheel_rear_left", x=69,y=386,x2=74,y2=434},
    TireRearRight = {img="wheel_rear_right", x=209,y=386,x2=213,y2=434},
    --
    DoorFrontLeft = {img="door_front_left", x=75,y=183,x2=81,y2=254},
    DoorFrontRight = {img="door_front_right", x=202,y=183,x2=209,y2=254},
    DoorRearRight = {img="door_rear_right", x=202,y=258,x2=209,y2=347},
    --
    Engine = {img="engine", x=112,y=535,x2=178,y2=576},
    --
    EngineDoor = {img="hood", x=107,y=465,x2=177,y2=471},
    --
    TrunkDoor = {img="trunk", x=81,y=157,x2=200,y2=238},
    --
    WindowFrontLeft = {img="window_front_left", x=81,y=183,x2=90,y2=254},
    WindowFrontRight = {img="window_front_right", x=193,y=183,x2=202,y2=254},
    WindowRearLeft = {img="window_rear_left", x=81,y=258,x2=90,y2=347},
    WindowRearRight = {img="window_rear_right", x=193,y=258,x2=202,y2=347},
    --
    Windshield = {img="window_windshield", x=90,y=169,x2=193,y2=196},
    --
    GasTank = {img="gastank", x=211,y=535,x2=269,y2=571},
    --
    Muffler = {img="muffler", x=13,y=535,x2=83,y2=571},
    --
    DAMNBumperFront = {img="bullbar", x=13,y=73,x2=55,y2=110},
    DAMNBumperRear = {img="bullbarr", x=175,y=73,x2=217,y2=110},
    DAMNWindshieldArmor = {img="windshield_armor", x=66,y=73,x2=108,y2=110},
    DAMNFrontLeftArmor = {img="window_front_left_armor", x=14,y=266,x2=54,y2=303},
    DAMNFrontRightArmor = {img="window_front_right_armor", x=227,y=266,x2=269,y2=303},
    DAMNRearLeftArmor = {img="window_rear_left_armor", x=14,y=306,x2=54,y2=344},
    DAMNRearRightArmor = {img="window_rear_right_armor", x=227,y=306,x2=269,y2=344},
    DAMNWindshieldRearArmor = {img="windshield_rear_armor", x=227,y=73,x2=269,y2=110},
}, 10, 30);
--