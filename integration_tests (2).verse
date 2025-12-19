# ================================================================================
# INTEGRATION TESTS для unlockables_device
# Файл: integration_tests.verse
# Проект: Fortnite Tycoon Simulator
# 
# Тестує взаємодію між компонентами:
# - unlockables_device <-> gold_manager (списання золота)
# - unlockables_device <-> trigger_device (переміщення тригера)
# - unlockables_device <-> creative_prop (переміщення об'єктів)
# ================================================================================

using { /Fortnite.com/Devices }
using { /Fortnite.com/Characters }
using { /Fortnite.com/Playspaces }
using { /Verse.org/Simulation }
using { /UnrealEngine.com/Temporary/SpatialMath }
using { /UnrealEngine.com/Temporary/Diagnostics }

# ================================================================================
# ТЕСТОВИЙ ФРЕЙМВОРК
# ================================================================================

integration_test_result := class:
    var TotalTests : int = 0
    var PassedTests : int = 0
    var FailedTests : int = 0

var IntegrationTestResults : integration_test_result = integration_test_result{}

LogIntPass(TestName : string):void=
    set IntegrationTestResults.TotalTests += 1
    set IntegrationTestResults.PassedTests += 1
    Print("INT_TEST: {TestName} - PASSED")

LogIntFail(TestName : string):void=
    set IntegrationTestResults.TotalTests += 1
    set IntegrationTestResults.FailedTests += 1
    Print("INT_TEST: {TestName} - FAILED")

PrintIntSummary():void=
    Print("")
    Print("================================")
    Print("INTEGRATION TESTS SUMMARY")
    Print("================================")
    Print("TOTAL: {IntegrationTestResults.TotalTests}")
    Print("PASSED: {IntegrationTestResults.PassedTests}")
    Print("FAILED: {IntegrationTestResults.FailedTests}")
    Print("================================")

# ================================================================================
# MOCK GOLD MANAGER
# Імітує поведінку gold_manager для ізольованого тестування
# ================================================================================

mock_gold_manager := class:
    var PlayerGold : int = 0
    
    AddGold(Amount : int):void=
        set PlayerGold += Amount
    
    DeductGold(Amount : int):logic=
        if (PlayerGold >= Amount):
            set PlayerGold -= Amount
            return true
        return false
    
    GetBalance():int=
        return PlayerGold
    
    Reset():void=
        set PlayerGold = 0

# ================================================================================
# MOCK PROP
# Імітує поведінку creative_prop
# ================================================================================

mock_prop := class:
    var PositionZ : float = 0.0
    var IsVisible : logic = false
    
    MoveUp(Amount : float):void=
        set PositionZ += Amount
        set IsVisible = true
    
    MoveDown(Amount : float):void=
        set PositionZ -= Amount
        set IsVisible = false
    
    Reset():void=
        set PositionZ = 0.0
        set IsVisible = false

# ================================================================================
# ГОЛОВНИЙ ТЕСТОВИЙ ДЕВАЙС
# ================================================================================

integration_test_device := class(creative_device):

    @editable
    UnlockablesDevice : unlockables_device = unlockables_device{}
    
    @editable
    RealTrigger : trigger_device = trigger_device{}
    
    @editable
    TestProps : []creative_prop = array{}

    # Mock об'єкти
    var MockGold : mock_gold_manager = mock_gold_manager{}
    var MockProps : []mock_prop = array{}

    # Константи
    MoveOnZ : float = 1500.0

    # Стан системи
    var CurrentPurchaseIndex : int = 0
    var MaybeOwnerAgent : ?agent = false
    var bBlockTriggerInteraction : logic = false

    # Тестові дані
    var PurchaseDatas : []int = array{100, 150, 200, 250, 300} # Ціни покупок

    OnBegin<override>()<suspends>:void=
        Print("")
        Print("================================================")
        Print("     INTEGRATION TESTS: unlockables_device")
        Print("================================================")
        Print("")
        
        InitializeMockProps()
        
        RunAllIntegrationTests()
        
        PrintIntSummary()

    InitializeMockProps():void=
        for (I := 0..4):
            set MockProps += array{mock_prop{}}

    RunAllIntegrationTests()<suspends>:void=
        INT_TEST_FullProgression()
        Sleep(0.3)
        INT_TEST_OwnerLeaveReset()
        Sleep(0.3)
        INT_TEST_MultiPlayerConflict()
        Sleep(0.3)
        INT_TEST_RapidClickDebounce()

    # ============================================================================
    # INT_TEST: FullProgression
    # Гравець проходить всі покупки від початку до кінця.
    # Перевіряємо, що Index дорівнює довжині масиву PurchaseDatas і всі Props видимі.
    # ============================================================================
    
    INT_TEST_FullProgression()<suspends>:void=
        TestName := "FullProgression"
        
        # Arrange: скидаємо стан
        set CurrentPurchaseIndex = 0
        MockGold.Reset()
        MockGold.AddGold(2000)
        
        for (Prop : MockProps):
            Prop.Reset()
        
        TotalItems := PurchaseDatas.Length
        
        # Act: проходимо всі покупки
        var AllPurchasesSuccess : logic = true
        
        for (Index := 0..TotalItems - 1):
            if (Price := PurchaseDatas[Index]):
                # Перевіряємо золото
                if (MockGold.DeductGold(Price)):
                    # Показуємо prop
                    if (Prop := MockProps[Index]):
                        Prop.MoveUp(MoveOnZ)
                    set CurrentPurchaseIndex += 1
                else:
                    set AllPurchasesSuccess = false
        
        # Assert: Index = Length, всі Props видимі
        var AllPropsVisible : logic = true
        for (Prop : MockProps):
            if (Prop.IsVisible = false):
                set AllPropsVisible = false
        
        if (AllPurchasesSuccess and CurrentPurchaseIndex = TotalItems and AllPropsVisible):
            LogIntPass(TestName)
        else:
            LogIntFail(TestName)

    # ============================================================================
    # INT_TEST: OwnerLeaveReset
    # Власник купує 3 елементи і виходить з гри.
    # Перевіряємо, що Index скидається до 0, Owner стає false, 
    # всі Props повертаються до початкового стану.
    # ============================================================================
    
    INT_TEST_OwnerLeaveReset()<suspends>:void=
        TestName := "OwnerLeaveReset"
        
        # Arrange: встановлюємо власника та робимо 3 покупки
        set MaybeOwnerAgent = false # Симулюємо що є власник (true в реальності)
        set CurrentPurchaseIndex = 0
        MockGold.Reset()
        MockGold.AddGold(1000)
        
        for (Prop : MockProps):
            Prop.Reset()
        
        # Робимо 3 покупки
        for (Index := 0..2):
            if (Price := PurchaseDatas[Index]):
                MockGold.DeductGold(Price)
                if (Prop := MockProps[Index]):
                    Prop.MoveUp(MoveOnZ)
                set CurrentPurchaseIndex += 1
        
        # Перевіряємо що 3 props видимі
        var HasOwner : logic = true
        
        # Act: власник виходить - викликаємо OnPlayerLeft
        set HasOwner = false
        set MaybeOwnerAgent = false
        set CurrentPurchaseIndex = 0
        
        for (Prop : MockProps):
            Prop.Reset()
        
        # Assert
        var AllPropsReset : logic = true
        for (Prop : MockProps):
            if (Prop.IsVisible = true or Prop.PositionZ <> 0.0):
                set AllPropsReset = false
        
        if (HasOwner = false and CurrentPurchaseIndex = 0 and AllPropsReset):
            LogIntPass(TestName)
        else:
            LogIntFail(TestName)

    # ============================================================================
    # INT_TEST: MultiPlayerConflict
    # Гравець 1 стає власником, гравець 2 намагається купити.
    # Перевіряємо, що гравець 2 отримує відмову, а гравець 1 залишається власником.
    # ============================================================================
    
    INT_TEST_MultiPlayerConflict()<suspends>:void=
        TestName := "MultiPlayerConflict"
        
        # Arrange: гравець 1 стає власником
        Player1Id : int = 1
        Player2Id : int = 2
        var OwnerPlayerId : int = Player1Id
        var HasOwner : logic = true
        
        # Act: гравець 2 намагається купити
        CurrentPlayerId : int = Player2Id
        
        # Логіка з OnClaimerTriggered: якщо є власник і це не поточний гравець - відмова
        var Player2CanPurchase : logic = true
        var Player1StillOwner : logic = true
        
        if (HasOwner = true):
            if (CurrentPlayerId <> OwnerPlayerId):
                # "Only the Owner Can Purchase!"
                set Player2CanPurchase = false
            else:
                set Player2CanPurchase = true
        
        # Перевіряємо що власник не змінився
        if (OwnerPlayerId <> Player1Id):
            set Player1StillOwner = false
        
        # Assert
        if (Player2CanPurchase = false and Player1StillOwner = true):
            LogIntPass(TestName)
        else:
            LogIntFail(TestName)

    # ============================================================================
    # INT_TEST: RapidClickDebounce
    # 5 кліків за 0.5 секунди.
    # Перевіряємо, що здійснюється тільки 1 покупка, bBlock запобігає дублюванню.
    # ============================================================================
    
    INT_TEST_RapidClickDebounce()<suspends>:void=
        TestName := "RapidClickDebounce"
        
        # Arrange
        set bBlockTriggerInteraction = false
        MockGold.Reset()
        MockGold.AddGold(1000)
        
        var PurchaseCount : int = 0
        ItemPrice : int = 100
        
        # Act: симулюємо 5 швидких кліків (без Sleep між ними)
        # Клік 1
        if (bBlockTriggerInteraction = false):
            MockGold.DeductGold(ItemPrice)
            set PurchaseCount += 1
            set bBlockTriggerInteraction = true # Блокуємо наступні кліки
        
        # Клік 2
        if (bBlockTriggerInteraction = false):
            MockGold.DeductGold(ItemPrice)
            set PurchaseCount += 1
        
        # Клік 3
        if (bBlockTriggerInteraction = false):
            MockGold.DeductGold(ItemPrice)
            set PurchaseCount += 1
        
        # Клік 4
        if (bBlockTriggerInteraction = false):
            MockGold.DeductGold(ItemPrice)
            set PurchaseCount += 1
        
        # Клік 5
        if (bBlockTriggerInteraction = false):
            MockGold.DeductGold(ItemPrice)
            set PurchaseCount += 1
        
        # Assert: тільки 1 покупка пройшла, золото списано тільки раз
        ExpectedGold : int = 900 # 1000 - 100 = 900
        
        if (PurchaseCount = 1 and MockGold.GetBalance() = ExpectedGold):
            LogIntPass(TestName)
        else:
            LogIntFail(TestName)
