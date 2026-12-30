local s_CSM_RoleManager_CharacterOperator = _SP.MakeClass(_SP.CommonDefine.LuaFilePath.SubModuleSystemBase)
local ChangeCharacterResultType = {
  Success = 0,
  Fail_Cooldown = 1,
  Fail_SystemStateForbidden = 2,
  Fail_InValidState = 3,
  Fail_Unknown = 4,
}
local function BuildSkillGrowthAttributeDataArray(skill_growth_data)
  local skill_growth_attribute_data_array = UE.TArray(UE.FSP_SkillGrowthAttributeData)
  if skill_growth_data == nil then
    return skill_growth_attribute_data_array
  end
  for _k2, skill_group in pairs(skill_growth_data) do
    local skill_growth_attribute_data = UE.FSP_SkillGrowthAttributeData()
    skill_growth_attribute_data.SkillGrowthID = skill_group.SkillGroupID or 0
    skill_growth_attribute_data.GrowthLevel = skill_group.level or 0
    skill_growth_attribute_data.GrowthSkillType = skill_group.GrowthSkillType or 0
    local damage_id_array = UE.TArray(UE.int32)
    if skill_group.damage_id_list ~= nil then
      for _k0, damage_id in ipairs(skill_group.damage_id_list) do
        damage_id_array:Add(damage_id)
      end
    end
    skill_growth_attribute_data.DamageIDs = damage_id_array
    local buff_id_array = UE.TArray(UE.int32)
    if skill_group.buff_id_list ~= nil then
      for _k1, buff_id in ipairs(skill_group.buff_id_list) do
        buff_id_array:Add(buff_id)
      end
    end
    skill_growth_attribute_data.BuffIDs = buff_id_array
    skill_growth_attribute_data_array:Add(skill_growth_attribute_data)
  end
  return skill_growth_attribute_data_array
end
function s_CSM_RoleManager_CharacterOperator:OnConstruct(WaitingList)
  local InputSys = self:GetOtherSubModule("InputSystem")
  if InputSys ~= nil then
    local inputAction = _SP.DataManager.DataEnumTypeConfig.InputAction
  end
  self.CachedCharacterLocation = _SP.BaseType.FVector:new(0, 0, 0)
  self.CachedCharacterRotation = _SP.BaseType.FRotator:new(0, 0, 0)
  self.CachedCharacterDirection = _SP.BaseType.FVector:new(0, 0, 0)
  self.characterTransform = _SP.TypeConversion.NewTransform(_SP.BaseType.FVector:new(0, 0, 0), _SP.BaseType.FRotator:new(0, 0, 0))
  self.WaitCreateCharacterData = nil
  self.elementAttributeInfo = {}
  self.OnEventRoleChanged = _SP.DeclarationUtil.LuaDelegate()
  self.switchCDActive = false
  self.switchCDElapsed = 0
  self.curRoleIndex = 1
  self.curRoleID = 0
  self.CharacterSwitchAudioDataTable = nil
  self.SpecialMoveDisableMap = {}
  self.currentCharacterInstIDMap = {}
  self._character_level_data_changed_bind_id = nil
  self._talent_data_changed_bind_id = nil
  self.onCurrentCharacterChangedEvent = _SP.DeclarationUtil.LuaMultiCastDelegate()
  self.onCharacterCreatedEvent = _SP.DeclarationUtil.LuaMultiCastDelegate()
  self.currentCharacterChangedHandle = _SP.CppEventCenter:RegisterCppEvent(UE.ESPGameLuaEvent.OnRoleManagerCharacterChanged, self, self.OnRoleManagerCharacterChangedCallbackFunc)
  self.ChangeRoleOperationHandle = _SP.CppEventCenter:RegisterCppEvent(UE.ESPGameLuaEvent.OnRoleManagerChangeControlRoleOperation, self, self.OnChangeRoleOperationCallbackFunc)
  self.enterWorldStateHandle = _SP.WorldStateSystem:RegisterOnWorldStateEnter(self, self.OnEnterWorldState)
  self.leaveWorldStateHandle = _SP.WorldStateSystem:RegisterOnWorldStateLeave(self, self.OnLeaveWorldState)
  local dbConfig = _SP.DataManager.DBConfig
  self.HealEffectFlag = false
  self.HealEffectHandle = nil
  self.RoleManager = UE.USPGameSystemManager.Get(_SP.OwningGameInstance):GetGameSystem(UE.USPRoleManagerSystem.StaticClass())
  if self.RoleManager == nil then
    _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:OnConstruct RoleManager is nil"))
    return
  end
  self.bSwitchCharacterDisabled = false
  self.bIsMuninHuginChangeMode = false
  self.AutoStandUpTimer = nil
  self:InitBattleAttributePropertyList()
  local roleManagerConfig = _SP.DataManager:GetTableRowByID(_SP.DataManager.DBConfig.TableType.C_RoleManagerConfig, 1)
  local NPCExposedShowConfig, _v0, _v1, _v2
  if roleManagerConfig then
    if roleManagerConfig.ConfigPath then
      if self.RoleManager:RequestLoadConfig(roleManagerConfig.ConfigPath) then
        _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:OnConstruct Load RoleManager Config Succeed")
        NPCExposedShowConfig = _SP.DataManager:GetTableRowByID(_SP.DataManager.DBConfig.TableType.C_RoleManagerConfig, 2)
        if NPCExposedShowConfig then
          if NPCExposedShowConfig.ConfigPath then
            if self.RoleManager:RequestLoadNPCExposedShowConfig(NPCExposedShowConfig.ConfigPath) then
              _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:OnConstruct Load NPC Exposed Show Config Succeed")
              self.RoleManager:OnConfigLoaded()
              _v0 = self
              _v1 = self.InitializeCharacterSwitchAudio
              _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
              _v1(_v0, _v2)
              return
            end
            _SP.Logger.LogCfgError("C_RoleManagerConfig", 2, nil, "s_CSM_RoleManager_CharacterOperator:OnConstruct Load NPC Exposed Show Config Failed")
            return
          end
          self.RoleManager:OnConfigLoaded()
          _v0 = self
          _v1 = self.InitializeCharacterSwitchAudio
          _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
          _v1(_v0, _v2)
          return
        end
        self.RoleManager:OnConfigLoaded()
        _v0 = self
        _v1 = self.InitializeCharacterSwitchAudio
        _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
        _v1(_v0, _v2)
        return
      end
      _SP.Logger.LogCfgError("C_RoleManagerConfig", 1, nil, "s_CSM_RoleManager_CharacterOperator:OnConstruct Load RoleManager Config Failed")
      return
    end
    NPCExposedShowConfig = _SP.DataManager:GetTableRowByID(_SP.DataManager.DBConfig.TableType.C_RoleManagerConfig, 2)
    if NPCExposedShowConfig then
      if NPCExposedShowConfig.ConfigPath then
        if self.RoleManager:RequestLoadNPCExposedShowConfig(NPCExposedShowConfig.ConfigPath) then
          _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:OnConstruct Load NPC Exposed Show Config Succeed")
          self.RoleManager:OnConfigLoaded()
          _v0 = self
          _v1 = self.InitializeCharacterSwitchAudio
          _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
          _v1(_v0, _v2)
          return
        end
        _SP.Logger.LogCfgError("C_RoleManagerConfig", 2, nil, "s_CSM_RoleManager_CharacterOperator:OnConstruct Load NPC Exposed Show Config Failed")
        return
      end
      self.RoleManager:OnConfigLoaded()
      _v0 = self
      _v1 = self.InitializeCharacterSwitchAudio
      _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
      _v1(_v0, _v2)
      return
    end
    self.RoleManager:OnConfigLoaded()
    _v0 = self
    _v1 = self.InitializeCharacterSwitchAudio
    _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
    _v1(_v0, _v2)
    return
  end
  NPCExposedShowConfig = _SP.DataManager:GetTableRowByID(_SP.DataManager.DBConfig.TableType.C_RoleManagerConfig, 2)
  if NPCExposedShowConfig then
    if NPCExposedShowConfig.ConfigPath then
      if self.RoleManager:RequestLoadNPCExposedShowConfig(NPCExposedShowConfig.ConfigPath) then
        _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:OnConstruct Load NPC Exposed Show Config Succeed")
        self.RoleManager:OnConfigLoaded()
        _v0 = self
        _v1 = self.InitializeCharacterSwitchAudio
        _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
        _v1(_v0, _v2)
        return
      end
      _SP.Logger.LogCfgError("C_RoleManagerConfig", 2, nil, "s_CSM_RoleManager_CharacterOperator:OnConstruct Load NPC Exposed Show Config Failed")
      return
    end
    self.RoleManager:OnConfigLoaded()
    _v0 = self
    _v1 = self.InitializeCharacterSwitchAudio
    _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
    _v1(_v0, _v2)
    return
  end
  self.RoleManager:OnConfigLoaded()
  _v0 = self
  _v1 = self.InitializeCharacterSwitchAudio
  _v2 = roleManagerConfig and roleManagerConfig.ConfigPath
  _v1(_v0, _v2)
end
function s_CSM_RoleManager_CharacterOperator:InitBattleAttributePropertyList()
  local C_BattleAttributeTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_BattleAttributeTable)
  if C_BattleAttributeTable == nil then
    _SP.Logger.LogCfgError("C_BattleAttributeTable", nil, nil, "s_CSM_RoleManager_CharacterOperator:InitBattleAttributePropertyList: C_BattleAttributeTable not found !")
    return
  end
  local AttrEnumToNameMap = _SP.DataManager:CreateReverseLookupTable(_SP.DataManager.DataEnumTypeConfig.Attr_Enum)
  local RowDataArray = UE.TArray(UE.FSP_BattleAttributePropertyRowData)
  for _k0, row in pairs(C_BattleAttributeTable) do
    local FSP_BattleAttributePropertyRowData = UE.FSP_BattleAttributePropertyRowData()
    FSP_BattleAttributePropertyRowData.Attr_Name = AttrEnumToNameMap[row.Attr_Enum]
    FSP_BattleAttributePropertyRowData.Allow_CharacterOnly = not not row.Allow_CharacterOnly
    FSP_BattleAttributePropertyRowData.Allow_MonsterOnly = not not row.Allow_MonsterOnly
    FSP_BattleAttributePropertyRowData.Allow_Permyriad = not not row.Allow_Permyriad
    FSP_BattleAttributePropertyRowData.Maximum = row.Maximum
    FSP_BattleAttributePropertyRowData.Minimum = row.Minimum
    FSP_BattleAttributePropertyRowData.Default = row.Default
    RowDataArray:Add(FSP_BattleAttributePropertyRowData)
  end
  self.RoleManager:InitBattleAttributePropertyList(RowDataArray)
end
function s_CSM_RoleManager_CharacterOperator:OnInitialize(waitingList)
  _SP.AudioUtil.LoadAudioEventAssetAsync(self.SubModuleConfig.CharacterSwitchAudioID, "RoleManager_CharacterSwitch")
  if self.RoleManager then
    self.RoleManager:LuaInitializeSystem()
  end
  if self.RoleManager then
    if not self.RoleManager:TryTeamDisable(true) then
      _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnInitialize TryTeamDisable true is Failed"))
    end
  else
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnInitialize TryTeamDisable true is Failed"))
  end
  self.GlobalTimeModule = self:GetOtherSubModule("GlobalTime")
  self.FastTickHandle = _SP.LuaCoreTicker:RegisterLuaCoreTick_FastTick(self, self.OnCoreTickFast)
  self:RequestObserveGameEffectPreload(self.SubModuleConfig.ObserveEffectID)
  self:RequestObserveGameEffectPreload(self.SubModuleConfig.CommonCameraRotationEffectID)
  self:RequestObserveGameEffectPreload(self.SubModuleConfig.NPCExposeWarningEffectID)
  local EEBModule = self:GetOtherSubModule("NPCEnterBattle")
  if EEBModule ~= nil then
    local GameEffectIDs = EEBModule:GetAllExposeNPCGameEffectIDs()
    local GEIDs_UEArray = UE.TArray(0)
    for _k0, gameEffectID in pairs(GameEffectIDs) do
      GEIDs_UEArray:Add(gameEffectID)
    end
    self.RoleManager:PreloadGameEffects(GEIDs_UEArray, UE.ESPGameEffectCallType.SPGECall_RoleManager_NPCExpose)
  end
  local PDDModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PDDModule == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnInitialize PlayerDetailDataModule is nil"))
  else
    local TeamDataSystem = PDDModule:GetSubModuleSystem("TeamData")
    self.OnActiveCharacterChangeHandle = TeamDataSystem:RegisterOnActiveTeamCharacterChange(self, self.OnActiveCharacterChange)
    self._character_level_data_changed_bind_id = PDDModule:RegisterCharacterLevelDataChangedDelegate(self, self.UpdateTrainingAttributes)
    self._talent_data_changed_bind_id = PDDModule:RegisterTalentDataChangedDelegate(self, self.UpdateTrainingAttributes)
    local currentActiveCharacters = TeamDataSystem:GetCurrentTeamCharacterIDs()
    if currentActiveCharacters then
      for _k1, inst_id in ipairs(currentActiveCharacters) do
        if inst_id ~= 0 then
          self:PreloadEnterExitBattleEffect(inst_id)
        end
      end
    end
  end
  if self.WaitCreateCharacterData == nil then
    _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:OnInitialize WaitCreateCharacterData is nil, make sure SubModule_RoleManager is initialized after PlayerDetailDataModule!"))
    return
  end
  if #self.WaitCreateCharacterData == 0 then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnInitialize WaitCreateCharacterData has no data"))
    return
  end
  local TArray = UE.TArray
  local SpawnAttributeArray = TArray(UE.FSP_AttributeInitDatas)
  for _k2, CharacterData in ipairs(self.WaitCreateCharacterData) do
    local PlayerAttributeData = self:GetNewCharacterData(CharacterData)
    SpawnAttributeArray:Add(PlayerAttributeData)
    self.currentCharacterInstIDMap[CharacterData.InstID] = true
  end
  local elementInfo = self:TranslateElementInfo(self.elementAttributeInfo)
  local MainCharacterID = _SP.NetWork.ServerGlobalConfig.default_character
  if MainCharacterID == nil then
    _SP.Logger.Log(string.format("s_CSM_RoleManager_CharacterOperator:BuildMainCharacterData _SP.NetWork.ServerGlobalConfig.default_character is nil"))
    MainCharacterID = 1001
    local value = _SP.DataManager:GetTablePairValue(_SP.DataManager.DBConfig.TableType.C_CharacterConfig, "MainCharacterID")
    if value ~= nil then
      MainCharacterID = math.floor(value)
    end
  end
  local CharacterPawnIDTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_CharacterPawnIDTable)
  if CharacterPawnIDTable then
    if CharacterPawnIDTable[MainCharacterID].PawnID then
      local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
      if PlayerDetailDataModule then
        local TeamData = PlayerDetailDataModule:GetSubModuleSystem("TeamData")
        if TeamData then
          local ServerActiveCharacterSlot = TeamData:GetActiveCharacterSlotIndexFromServer()
          if ServerActiveCharacterSlot == nil then
            _SP.Logger.LogFormat(string.format("s_CSM_RoleManager_CharacterOperator:OnRoleManagerCharacterCreatedCallbackFunc ServerActiveCharacterSlot is nil"))
            ServerActiveCharacterSlot = 1
          end
          self.RoleManager:CreateProtagonist(PlayerDetailDataModule:GetCurrentMainCharacterID())
          self:_RefreshCharacterAssembleSkinID()
          local InitCharacterIndex = TeamData:GetCurrentCharacterSlotToIndex(ServerActiveCharacterSlot) or 1
          self.RoleManager:CreateCharacterFromLuaData(SpawnAttributeArray, self.characterTransform, elementInfo, InitCharacterIndex - 1)
          self.RoleManagerCharacterCreatedHandle = _SP.CppEventCenter:RegisterCppEvent(UE.ESPGameLuaEvent.OnRoleManagerCharacterCreated, self, self.OnRoleManagerCharacterCreatedCallbackFunc)
          if self.RoleManagerCharacterCreatedHandle then
            self.WaitingListHandle = waitingList:RegisterWaitingList("RoleManager_CreateCharacters")
          else
            _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:OnInitialize RegisterCppEvent OnRoleManagerCharacterCreated Failed")
          end
          local EffectIDArray = UE.TArray(0)
          EffectIDArray:Add(self.SubModuleConfig.HPIncreaseEffectID)
          self.HealEffectHandle = self.RoleManager:PreloadGameEffects(EffectIDArray, UE.ESPGameEffectCallType.SPGECall_Lua_HealEffect)
          return
        end
        _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : TeamDataSystem is nil")
        return
      end
      _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : PlayerDetailDataModule is nil")
      return
    end
    _SP.Logger.LogErrorFormat("s_CSM_RoleManager_CharacterOperator:BuildMainCharacterData CharacterPawnIDTable[%q] is nil", MainCharacterID)
    return
  end
  _SP.Logger.LogCfgError("C_CharacterPawnIDTable", nil, nil, "s_CSM_RoleManager_CharacterOperator:CreateCharacterList CharacterPawnIDTable is nil")
end
function s_CSM_RoleManager_CharacterOperator:OnActive(WaitingList)
  if self.RoleManager then
    self.RoleManager:LuaActiveSystem()
  end
  if _SP.CameraSystem then
    _SP.CameraSystem:ResetCameraRotation()
  end
  if self.RoleManager then
    if not self.RoleManager:TryTeamDisable(false) then
      _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnActive TryTeamDisable false is Failed"))
    end
  else
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnActive TryTeamDisable false is Failed"))
  end
end
function s_CSM_RoleManager_CharacterOperator:CreateCharacterList(tCreateCharacterInfo, InElementAttributeInfo)
  self.elementAttributeInfo = InElementAttributeInfo
  self.WaitCreateCharacterData = tCreateCharacterInfo
end
function s_CSM_RoleManager_CharacterOperator:BuildMainCharacterData()
  local characterID = _SP.NetWork.ServerGlobalConfig.default_character
  if characterID == nil then
    _SP.Logger.Log(string.format("s_CSM_RoleManager_CharacterOperator:BuildMainCharacterData _SP.NetWork.ServerGlobalConfig.default_character is nil"))
    characterID = 1001
    local CharacterPawnIDTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_CharacterConfig)
    if CharacterPawnIDTable ~= nil then
      characterID = math.floor(CharacterPawnIDTable.MainCharacterID)
    end
  end
  local CharacterPawnIDTable_2 = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_CharacterPawnIDTable)
  if CharacterPawnIDTable_2 then
    if CharacterPawnIDTable_2[characterID] then
      local PlayerAttributeData = UE.FSP_AttributeInitDatas()
      PlayerAttributeData.InstID = characterID
      PlayerAttributeData.PawnID = CharacterPawnIDTable_2[characterID].PawnID
      PlayerAttributeData.CharacterID = characterID
      return PlayerAttributeData
    end
    _SP.Logger.LogErrorFormat("s_CSM_RoleManager_CharacterOperator:BuildMainCharacterData CharacterPawnIDTable[%q] is nil", characterID)
    return nil
  end
  return false
end
function s_CSM_RoleManager_CharacterOperator:OnEnterBattle_CollectBattleInitData()
  local SilverCreatureSubModule = self:GetOtherSubModule("SilverCreatureSystem")
  local MainModuleType = _SP.ModuleManager.CurrentModuleType
  if SilverCreatureSubModule then
    if MainModuleType == _SP.CommonDefine.ModuleType.WantedPoster then
      SilverCreatureSubModule:SummonAllSilverCreature()
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator : SummonAllSilverCreature")
    elseif MainModuleType == _SP.CommonDefine.ModuleType.Dungeon then
      SilverCreatureSubModule:SummonAllSilverCreature()
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator : SummonAllSilverCreature")
    else
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator : SilverCreatureSubModule is nil, will not summon silver creature")
    end
  else
    _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator : SilverCreatureSubModule is nil, will not summon silver creature")
  end
end
function s_CSM_RoleManager_CharacterOperator:OnPostFight_ClearBattleSystemData()
  local SilverCreatureSubModule = self:GetOtherSubModule("SilverCreatureSystem")
  local MainModuleType = _SP.ModuleManager.CurrentModuleType
  if SilverCreatureSubModule then
    if MainModuleType == _SP.CommonDefine.ModuleType.WantedPoster then
      SilverCreatureSubModule:UnSummonAllSilverCreature()
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator : UnSummonAllSilverCreature")
    elseif MainModuleType == _SP.CommonDefine.ModuleType.Dungeon then
      SilverCreatureSubModule:UnSummonAllSilverCreature()
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator : UnSummonAllSilverCreature")
    end
  end
end
function s_CSM_RoleManager_CharacterOperator:RefreshBattleAttributesToCharacters()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:RefreshBattleAttributesToCharacters RoleManager is nil"))
    return
  end
  if not _SP.NetWork:IsNetMode() then
    self:InitTeamCharacterAttributes()
  end
  local OutsideBuffSubModule = self:GetOtherSubModule("OutsideBuff")
  if OutsideBuffSubModule ~= nil then
    if self.RoleManager ~= nil then
      local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
      if PlayerDetailDataModule == nil then
        local FSP_PlayerBuffEffectInitData_2 = OutsideBuffSubModule:GetCharacterBuffEffectInitData(0)
        if FSP_PlayerBuffEffectInitData_2 ~= nil then
          self.RoleManager:InitPlayerBuffEffectInitData(FSP_PlayerBuffEffectInitData_2)
        end
      else
        local team_inst_id_list = PlayerDetailDataModule:GetCurrentTeamInstIDList()
        if team_inst_id_list ~= nil then
          for _k0, inst_id in pairs(team_inst_id_list) do
            if inst_id ~= 0 then
              local FSP_PlayerBuffEffectInitData = OutsideBuffSubModule:GetCharacterBuffEffectInitData(inst_id)
              if FSP_PlayerBuffEffectInitData ~= nil then
                self.RoleManager:InitPlayerBuffEffectInitData(FSP_PlayerBuffEffectInitData)
              end
            end
          end
        end
      end
    end
  end
  self:GetTeamGemData()
  _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:RefreshBattleAttributesToCharacters completed.")
end
function s_CSM_RoleManager_CharacterOperator:OnRoleManagerCharacterCreatedCallbackFunc()
  if self.WaitingListHandle then
    self.WaitingListHandle:OnWaitingOver()
    self.WaitingListHandle = nil
  end
  if self.RoleManagerCharacterCreatedHandle then
    _SP.CppEventCenter:UnRegisterCppEvent(self.RoleManagerCharacterCreatedHandle)
    self.RoleManagerCharacterCreatedHandle = nil
  end
  self.onCharacterCreatedEvent:Broadcast()
  local MainModuleType = _SP.ModuleManager.CurrentModuleType
  local SilverCreatureSubModule = self:GetOtherSubModule("SilverCreatureSystem")
  if SilverCreatureSubModule then
    if MainModuleType == _SP.CommonDefine.ModuleType.BigWorld then
      SilverCreatureSubModule:SummonAllSilverCreature()
    end
  end
end
function s_CSM_RoleManager_CharacterOperator:InitializeCharacterSwitchAudio(roleManagerConfigPath)
  self.CharacterSwitchAudioDataTable = nil
  if roleManagerConfigPath then
    local loadedRoleManagerConfig = _SP.LoadManager:ResolveObject(roleManagerConfigPath)
    if loadedRoleManagerConfig then
      self.CharacterSwitchAudioDataTable = loadedRoleManagerConfig.DT_CharacterSwitchAudio
      if self.CharacterSwitchAudioDataTable then
        local rowStruct = self.CharacterSwitchAudioDataTable.RowStruct
        if rowStruct then
          if UE.UKismetSystemLibrary.GetObjectName(rowStruct) ~= "SPCharacterSwitchAudioRow" then
            _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:InitializeCharacterSwitchAudio invalid RowStruct")
            self.CharacterSwitchAudioDataTable = nil
          end
        else
          _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:InitializeCharacterSwitchAudio invalid RowStruct")
          self.CharacterSwitchAudioDataTable = nil
        end
        return
      end
      _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:InitializeCharacterSwitchAudio DT_CharacterSwitchAudio is nil")
      return
    end
    _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:InitializeCharacterSwitchAudio RoleManagerConfig is nil")
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:TryPlayCharacterSwitchAudio()
  if self.CharacterSwitchAudioDataTable then
    local controlledPawn = UE.UGameplayStatics.GetPlayerPawn(_SP.GetWorld(), 0)
    if controlledPawn then
      if controlledPawn:IsValid() then
        local actorInfo = controlledPawn:GetComponentByClass(UE.USPActorInfo.StaticClass())
        if actorInfo then
          if actorInfo:IsValid() then
            local pawnID = actorInfo.ActorSubTypeID
            if pawnID then
              if pawnID <= 0 then
                return
              end
              local audioRow = UE.FSPCharacterSwitchAudioRow()
              local found = UE.UDataTableFunctionLibrary.GetDataTableRowFromName(self.CharacterSwitchAudioDataTable, tostring(pawnID), audioRow)
              if found then
                if audioRow.EventId <= 0 then
                  return
                end
                UE.USPSystemFunctionLibrary.PlayAudioAtActorSync(audioRow.EventId, controlledPawn, "s_CSM_RoleManager_CharacterOperator:OnRoleManagerCharacterChangedCallbackFunc", false)
                return
              end
              return
            end
            return
          end
          return
        end
        return
      end
      return
    end
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:OnRoleManagerCharacterChangedCallbackFunc(characterIndex)
  self.curRoleIndex = characterIndex + 1
  _SP.AudioUtil.PlayAudioAt2DAsync(self.SubModuleConfig.CharacterSwitchAudioID)
  self:TryPlayCharacterSwitchAudio()
  if self.onCurrentCharacterChangedEvent then
    local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
    if PlayerDetailDataModule then
      local TeamData = PlayerDetailDataModule:GetSubModuleSystem("TeamData")
      if TeamData then
        local roleList = TeamData:GetCurrentTeamCharacterIDs()
        local Slot = TeamData:GetCurrentCharacterIndexToSlot(self.curRoleIndex)
        self.curRoleID = roleList[Slot]
        self.onCurrentCharacterChangedEvent:Broadcast(characterIndex + 1)
        local CommonUISubModule = self:GetOtherSubModule("CommonUISubModule")
        if CommonUISubModule then
          local reactorSystem = CommonUISubModule:GetSubModuleSystem("ReactorSystem")
          if reactorSystem then
            local UISkillButtonModule = self:GetOtherSubModule("UISkillButton")
            if UISkillButtonModule then
              local reactorLevelValue, curReactorValue, isShow = reactorSystem:GetReactorPredictValueAndReactorThirdLevel()
              if reactorLevelValue <= curReactorValue then
                UISkillButtonModule:SetShowVX_LeftKey(true, isShow)
              else
                UISkillButtonModule:SetShowVX_LeftKey(false)
              end
            end
            return
          end
          _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : ReactorSystem is nil")
          return
        end
        return
      end
      _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : TeamData is nil")
      return
    end
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : PlayerDetailDataModule is nil")
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:OnChangeRoleOperationCallbackFunc(OperationValue)
  if OperationValue ~= nil then
    local LogicKeyValueCollection = _SP.DataManager.DataEnumTypeConfig.InputLogicKey
    if LogicKeyValueCollection.LK_Key_1 <= OperationValue then
      if OperationValue <= LogicKeyValueCollection.LK_Key_4 then
        local RoleSlot = OperationValue - LogicKeyValueCollection.LK_Key_1 + 1
        _SP.Logger.Log("OnChangeRoleOperationCallbackFunc OperationValue:" .. tostring(OperationValue) .. " RoleSlot:" .. tostring(RoleSlot))
        self:ChangeCharacterByShortcut(RoleSlot)
      end
    end
    if LogicKeyValueCollection.LK_Key_PageUp == OperationValue then
      _SP.Logger.Log("OnChangeRoleOperationCallbackFunc OperationValue:" .. tostring(OperationValue))
      self:ChangeNextRole(false)
    end
    if LogicKeyValueCollection.LK_Key_PageDown == OperationValue then
      _SP.Logger.Log("OnChangeRoleOperationCallbackFunc OperationValue:" .. tostring(OperationValue))
      self:ChangeNextRole(true)
    end
  end
end
function s_CSM_RoleManager_CharacterOperator:GetCurRoleIndex()
  return self.curRoleIndex
end
function s_CSM_RoleManager_CharacterOperator:GetCurRoleID()
  return self.curRoleID
end
function s_CSM_RoleManager_CharacterOperator:InitSingleCharacterAttribute(tAttributeInitInfo)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:InitSingleCharacterAttribute RoleManager is nil"))
    return
  end
  local SP_AttributeInitDatas = UE.FSP_AttributeInitDatas()
  SP_AttributeInitDatas.InstID = tAttributeInitInfo.InstID
  SP_AttributeInitDatas.CharacterID = tAttributeInitInfo.CharacterID
  SP_AttributeInitDatas.PawnID = tAttributeInitInfo.PawnID
  SP_AttributeInitDatas.Level = tAttributeInitInfo.Level
  local AllInitData = UE.TArray(UE.FSP_AttributeInitData)
  for _k0, AttributeData in pairs(tAttributeInitInfo.InitDatas) do
    local SP_AttributeInitData = UE.FSP_AttributeInitData()
    SP_AttributeInitData.AttributeType = AttributeData.AttributeType
    SP_AttributeInitData.BaseValue = AttributeData.BaseValue
    SP_AttributeInitData.BaseValue_Extra = AttributeData.BaseValue_Extra
    SP_AttributeInitData.InitValue = AttributeData.InitValue
    SP_AttributeInitData.ModValue_Add = AttributeData.ModValue_Add
    SP_AttributeInitData.ModValue_Multi = AttributeData.ModValue_Multi
    AllInitData:Add(SP_AttributeInitData)
  end
  SP_AttributeInitDatas.InitData = AllInitData
  self.RoleManager:InitCharacterAttribute(SP_AttributeInitDatas)
end
function s_CSM_RoleManager_CharacterOperator:UpdateCharacterAttribute(tCharacterAttributeInfo)
  local RoleManager = UE.USPGameSystemManager.Get(_SP.OwningGameInstance):GetGameSystem(UE.USPRoleManagerSystem.StaticClass())
  if RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:UpdateCharacterAttribute RoleManager is nil"))
    return
  end
  local UpdateAttributeDataList = UE.FSP_AttributeModUpdateDataSet()
  if tCharacterAttributeInfo.AttributeType then
    if tCharacterAttributeInfo.Mod_Additive then
      if tCharacterAttributeInfo.Mod_Multi then
        local AttributeModUpdateData = UE.FSP_AttributeModUpdateData()
        AttributeModUpdateData.AttributeType = tCharacterAttributeInfo.AttributeType
        AttributeModUpdateData.Mod_Additive = tCharacterAttributeInfo.Mod_Additive
        AttributeModUpdateData.Mod_Multi = tCharacterAttributeInfo.Mod_Multi
        UpdateAttributeDataList.AttributeOverrideDataList:Add(AttributeModUpdateData)
      end
    end
  end
  local UpdateAttributeMap = UE.TMap(0, UE.FSP_AttributeModUpdateDataSet)
  UpdateAttributeMap:Add(tCharacterAttributeInfo.CharacterID, UpdateAttributeDataList)
  RoleManager:UpdateCharacterAttribute(UpdateAttributeMap)
end
function s_CSM_RoleManager_CharacterOperator:SetSwitchCharacterDisabled(Disabled)
  local IsChanged = self.bSwitchCharacterDisabled ~= Disabled
  self.bSwitchCharacterDisabled = Disabled
  return IsChanged
end
function s_CSM_RoleManager_CharacterOperator:OnUnInitialize()
  _SP.Logger.Log("s_CSM_RoleManager_CreateCharacter:OnUnInitialize")
  if self.RoleManagerCharacterCreatedHandle then
    _SP.CppEventCenter:UnRegisterCppEvent(self.RoleManagerCharacterCreatedHandle)
    self.RoleManagerCharacterCreatedHandle = nil
  end
  if self.currentCharacterChangedHandle then
    _SP.CppEventCenter:UnRegisterCppEvent(self.currentCharacterChangedHandle)
  end
  if self.ChangeRoleOperationHandle then
    _SP.CppEventCenter:UnRegisterCppEvent(self.ChangeRoleOperationHandle)
  end
  _SP.AudioUtil.ReleaseAudioEventAsset(self.SubModuleConfig.CharacterSwitchAudioID)
  if self.FastTickHandle ~= nil then
    _SP.LuaCoreTicker:UnRegisterLuaCoreTick_FastTick(self.FastTickHandle)
    self.FastTickHandle = nil
  end
  _SP.WorldStateSystem:UnRegisterOnWorldStateEnter(self.enterWorldStateHandle)
  _SP.WorldStateSystem:UnRegisterOnWorldStateLeave(self.leaveWorldStateHandle)
  if self.OnActiveCharacterChangeHandle then
    local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
    if PlayerDetailDataModule then
      local TeamData = PlayerDetailDataModule:GetSubModuleSystem("TeamData")
      if TeamData then
        TeamData:UnRegisterOnActiveTeamCharacterChange(self.OnActiveCharacterChangeHandle)
      end
    end
    self.OnActiveCharacterChangeHandle = nil
  end
  local PlayerDetailDataModule_2 = self:GetOtherSubModule("PlayerDetailDataModule")
  if self._character_level_data_changed_bind_id ~= nil then
    if PlayerDetailDataModule_2 ~= nil then
      PlayerDetailDataModule_2:UnRegisterCharacterLevelDataChangedDelegate(self._character_level_data_changed_bind_id)
    end
    self._character_level_data_changed_bind_id = nil
  end
  if self._talent_data_changed_bind_id ~= nil then
    if PlayerDetailDataModule_2 ~= nil then
      PlayerDetailDataModule_2:UnRegisterTalentDataChangedDelegate(self._talent_data_changed_bind_id)
    end
    self._talent_data_changed_bind_id = nil
  end
  if self.RoleManager then
    self.RoleManager:LuaDeactivateSystem()
  end
  self.HealEffectFlag = false
  if self.HealEffectHandle ~= nil then
    self.RoleManager:UnloadGameEffects(self.HealEffectHandle)
    self.HealEffectHandle = nil
  end
  if self.RoleManager then
    self.RoleManager:LuaUninitializeSystem()
  end
  self.SpecialMoveDisableMap = {}
  self.bIsMuninHuginChangeMode = false
  self.CharacterSwitchAudioDataTable = nil
end
function s_CSM_RoleManager_CharacterOperator:ChangeCharacterByShortcut(Slot)
  _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ChangeCharacterByShortcut Slot: %d", Slot)
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule then
    local TeamData = PlayerDetailDataModule:GetSubModuleSystem("TeamData")
    if TeamData then
      local CharacterIndex = TeamData:GetCurrentCharacterSlotToIndex(Slot)
      if CharacterIndex then
        local Result = self.ParentSubModule.FunctionDispatcher:ChangeCharacter(CharacterIndex)
        if Result == ChangeCharacterResultType.Fail_InValidState then
          local popup = self:GetOtherSubModule("Popup")
          if popup then
            popup:OnNeedOpenReviveWidget(Slot)
          end
          return
        end
        return
      end
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:ChangeCharacterByShortcut Slot invalid. Don't change")
      return
    end
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:ChangeCharacterByShortcut TeamDataSystem is nil")
    return
  end
  _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:ChangeCharacterByShortcut PlayerDetailDataModule is nil")
end
function s_CSM_RoleManager_CharacterOperator:IsSwitchCooldownActive()
  return self.switchCDActive
end
function s_CSM_RoleManager_CharacterOperator:_TriggerSwitchCD()
  self.switchCDActive = true
  self.switchCDElapsed = 0
end
function s_CSM_RoleManager_CharacterOperator:_TickSwitchCD(DeltaTime)
  if self.switchCDActive then
    local elapsed = self.switchCDElapsed + DeltaTime
    local total = self.SubModuleConfig.ChangeRoleCDTime
    local remaining = total - elapsed
    local ended = remaining <= 0
    local _v0 = self.OnEventRoleChanged
    _v0:ExecuteIfBind(ended and 0 or remaining, total)
    if ended then
      self.switchCDActive = false
      self.switchCDElapsed = 0
    else
      self.switchCDElapsed = elapsed
    end
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:CanSwitchInCharacter(characterIndex)
  local SystemFunctionController = self:GetOtherSubModule("SystemFunctionController")
  if SystemFunctionController then
    local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
    local TeamData = PlayerDetailDataModule and PlayerDetailDataModule:GetSubModuleSystem("TeamData")
    if TeamData then
      local slot = TeamData:GetCurrentCharacterIndexToSlot(characterIndex)
      local characterIDList = TeamData:GetCurrentTeamCharacterCharacterIDsConst()
      local targetCharacterID = slot and characterIDList and characterIDList[slot]
      if targetCharacterID then
        local rules = SystemFunctionController:GetCharacterSwitchInRules(targetCharacterID)
        for _k0, rule in pairs(rules or {}) do
          local disableInfo, systemFunctionType = SystemFunctionController:GetSystemFunctionDisableInfoByReason(rule.DisableSource)
          if disableInfo then
            return false, {CharacterID = targetCharacterID, DisableSource = rule.DisableSource, ToastID = rule.DisableToast, DisableInfo = disableInfo, SystemFunctionType = systemFunctionType}
          end
        end
        return true, nil
      end
      return true, nil
    end
    return true, nil
  end
  return true, nil
end
function s_CSM_RoleManager_CharacterOperator:ShowSwitchInForbiddenToast(forbiddenInfo)
  local disableInfo = forbiddenInfo and forbiddenInfo.DisableInfo
  local disableParams = disableInfo and disableInfo.DisableParams
  local toastID = forbiddenInfo and forbiddenInfo.ToastID or disableParams and disableParams.ToastID
  if toastID then
    if toastID == 0 then
      return
    end
    local popup = self:GetOtherSubModule("Popup")
    local popupSystem = popup and popup:GetSubModuleSystem("PopupSystem")
    if popupSystem then
      popupSystem:ShowToastWidgetByID(toastID)
    end
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:ChangeCharacter(character_index)
  _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ChangeCharacter index: %d", character_index)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ChangeCharacter RoleManager is nil"))
    return ChangeCharacterResultType.Fail_Unknown
  end
  local isCurrentCharacter = character_index == self.curRoleIndex
  local InputDeviceType, FocusModule, disableInfo, toast, canSwitchIn, forbiddenInfo, targetIndex, bSwitchSuccess, bUpdateCurRoleIndex, isOnlySurvivorSelfSwitch, bBackstageOnly, castResult
  if isCurrentCharacter then
    if self.RoleManager:IsInFight() then
      if self.bSwitchCharacterDisabled then
        _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:ChangeCharacter SwitchCharacterDisabled by SystemFunctionController")
        InputDeviceType = _SP.GameSettingSystem:GetCurrentInputDevice()
        if InputDeviceType == UE.EHardwareDevicePrimaryType.Gamepad then
          FocusModule = self:GetOtherSubModule("FocusSubModule")
          if FocusModule then
            if FocusModule:IsAbsorbing() then
              return ChangeCharacterResultType.Fail_SystemStateForbidden
            end
            if FocusModule:IsCaptureHolding() then
              return ChangeCharacterResultType.Fail_SystemStateForbidden
            end
            disableInfo = _SP.SystemFunctionController:GetSystemFunctionDisableInfo(_SP.DataManager.DataEnumTypeConfig.SystemFunctionType.SwitchCharacter)
            if disableInfo then
              for _k0, disableInfoData in pairs(disableInfo) do
                if disableInfoData.DisableParams then
                  toast = disableInfoData.DisableParams.ToastID
                  if toast then
                    if toast ~= 0 then
                      self:GetOtherSubModule("Popup"):GetSubModuleSystem("PopupSystem"):ShowToastWidgetByID(toast)
                      return ChangeCharacterResultType.Fail_SystemStateForbidden
                    end
                  end
                end
              end
              return ChangeCharacterResultType.Fail_SystemStateForbidden
            end
            return ChangeCharacterResultType.Fail_SystemStateForbidden
          end
          disableInfo = _SP.SystemFunctionController:GetSystemFunctionDisableInfo(_SP.DataManager.DataEnumTypeConfig.SystemFunctionType.SwitchCharacter)
          if disableInfo then
            for _k0, disableInfoData in pairs(disableInfo) do
              if disableInfoData.DisableParams then
                toast = disableInfoData.DisableParams.ToastID
                if toast then
                  if toast ~= 0 then
                    self:GetOtherSubModule("Popup"):GetSubModuleSystem("PopupSystem"):ShowToastWidgetByID(toast)
                    return ChangeCharacterResultType.Fail_SystemStateForbidden
                  end
                end
              end
            end
            return ChangeCharacterResultType.Fail_SystemStateForbidden
          end
          return ChangeCharacterResultType.Fail_SystemStateForbidden
        end
        disableInfo = _SP.SystemFunctionController:GetSystemFunctionDisableInfo(_SP.DataManager.DataEnumTypeConfig.SystemFunctionType.SwitchCharacter)
        if disableInfo then
          for _k0, disableInfoData in pairs(disableInfo) do
            if disableInfoData.DisableParams then
              toast = disableInfoData.DisableParams.ToastID
              if toast then
                if toast ~= 0 then
                  self:GetOtherSubModule("Popup"):GetSubModuleSystem("PopupSystem"):ShowToastWidgetByID(toast)
                  return ChangeCharacterResultType.Fail_SystemStateForbidden
                end
              end
            end
          end
          return ChangeCharacterResultType.Fail_SystemStateForbidden
        end
        return ChangeCharacterResultType.Fail_SystemStateForbidden
      end
      canSwitchIn, forbiddenInfo = self:CanSwitchInCharacter(character_index)
      if canSwitchIn then
        if self:IsSwitchCooldownActive() then
          _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:ChangeCharacter in CD, can not change")
          return ChangeCharacterResultType.Fail_Cooldown
        end
        targetIndex = character_index - 1
        bSwitchSuccess = false
        bUpdateCurRoleIndex = true
        isOnlySurvivorSelfSwitch = isCurrentCharacter and self.RoleManager:IsInFight() and self.RoleManager:FindNextHealthyCharacterIndex(targetIndex) == -1
        if isOnlySurvivorSelfSwitch then
          _SP.Logger.LogWarn(string.format("[CurrentCharacterChangeRoleSkill] Sole-survivor self-switch is disabled: single-person chain skill removed. CharacterIndex=%d TargetIndex=%d", character_index, targetIndex))
        elseif _SP.GMSystem then
          if _SP.GMSystem.CoaxialTest_2Plus2Enabled then
            bSwitchSuccess = self.RoleManager:CoaxialTest_TryRequestSwitch2Plus2(targetIndex)
          elseif _SP.GMSystem then
            if _SP.GMSystem.CoaxialTest_NMEnabled then
              if _SP.GMSystem.CoaxialTest_SyncNMRoleModesToRoleManager then
                _SP.GMSystem:CoaxialTest_SyncNMRoleModesToRoleManager(self.RoleManager)
              end
              bBackstageOnly = _SP.GMSystem.CoaxialTest_IsNMRoleBackstageOnly and _SP.GMSystem:CoaxialTest_IsNMRoleBackstageOnly(character_index)
              bUpdateCurRoleIndex = not bBackstageOnly
              bSwitchSuccess = self.RoleManager:CoaxialTest_TryRequestSwitchNM(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
            elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
              bUpdateCurRoleIndex = false
              castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
              bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
            else
              bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
            end
          elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
            bUpdateCurRoleIndex = false
            castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
            bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
          else
            bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
          end
        elseif _SP.GMSystem then
          if _SP.GMSystem.CoaxialTest_NMEnabled then
            if _SP.GMSystem.CoaxialTest_SyncNMRoleModesToRoleManager then
              _SP.GMSystem:CoaxialTest_SyncNMRoleModesToRoleManager(self.RoleManager)
            end
            bBackstageOnly = _SP.GMSystem.CoaxialTest_IsNMRoleBackstageOnly and _SP.GMSystem:CoaxialTest_IsNMRoleBackstageOnly(character_index)
            bUpdateCurRoleIndex = not bBackstageOnly
            bSwitchSuccess = self.RoleManager:CoaxialTest_TryRequestSwitchNM(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
          elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
            bUpdateCurRoleIndex = false
            castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
            bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
          else
            bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
          end
        elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
          bUpdateCurRoleIndex = false
          castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
          bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
        else
          bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
        end
        if bSwitchSuccess then
          _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ChangeCharacter ChangeCharacter to index: %d", character_index)
          if bUpdateCurRoleIndex then
            self.curRoleIndex = character_index
          end
          self:_TriggerSwitchCD()
          return ChangeCharacterResultType.Success
        end
        _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ChangeCharacter TryChangeCharacter failed index: %d", character_index)
        return ChangeCharacterResultType.Fail_InValidState
      end
      self:ShowSwitchInForbiddenToast(forbiddenInfo)
      return ChangeCharacterResultType.Fail_SystemStateForbidden
    end
    return ChangeCharacterResultType.Success
  end
  if self.bSwitchCharacterDisabled then
    _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:ChangeCharacter SwitchCharacterDisabled by SystemFunctionController")
    InputDeviceType = _SP.GameSettingSystem:GetCurrentInputDevice()
    if InputDeviceType == UE.EHardwareDevicePrimaryType.Gamepad then
      FocusModule = self:GetOtherSubModule("FocusSubModule")
      if FocusModule then
        if FocusModule:IsAbsorbing() then
          return ChangeCharacterResultType.Fail_SystemStateForbidden
        end
        if FocusModule:IsCaptureHolding() then
          return ChangeCharacterResultType.Fail_SystemStateForbidden
        end
        disableInfo = _SP.SystemFunctionController:GetSystemFunctionDisableInfo(_SP.DataManager.DataEnumTypeConfig.SystemFunctionType.SwitchCharacter)
        if disableInfo then
          for _k0, disableInfoData in pairs(disableInfo) do
            if disableInfoData.DisableParams then
              toast = disableInfoData.DisableParams.ToastID
              if toast then
                if toast ~= 0 then
                  self:GetOtherSubModule("Popup"):GetSubModuleSystem("PopupSystem"):ShowToastWidgetByID(toast)
                  return ChangeCharacterResultType.Fail_SystemStateForbidden
                end
              end
            end
          end
          return ChangeCharacterResultType.Fail_SystemStateForbidden
        end
        return ChangeCharacterResultType.Fail_SystemStateForbidden
      end
      disableInfo = _SP.SystemFunctionController:GetSystemFunctionDisableInfo(_SP.DataManager.DataEnumTypeConfig.SystemFunctionType.SwitchCharacter)
      if disableInfo then
        for _k0, disableInfoData in pairs(disableInfo) do
          if disableInfoData.DisableParams then
            toast = disableInfoData.DisableParams.ToastID
            if toast then
              if toast ~= 0 then
                self:GetOtherSubModule("Popup"):GetSubModuleSystem("PopupSystem"):ShowToastWidgetByID(toast)
                return ChangeCharacterResultType.Fail_SystemStateForbidden
              end
            end
          end
        end
        return ChangeCharacterResultType.Fail_SystemStateForbidden
      end
      return ChangeCharacterResultType.Fail_SystemStateForbidden
    end
    disableInfo = _SP.SystemFunctionController:GetSystemFunctionDisableInfo(_SP.DataManager.DataEnumTypeConfig.SystemFunctionType.SwitchCharacter)
    if disableInfo then
      for _k0, disableInfoData in pairs(disableInfo) do
        if disableInfoData.DisableParams then
          toast = disableInfoData.DisableParams.ToastID
          if toast then
            if toast ~= 0 then
              self:GetOtherSubModule("Popup"):GetSubModuleSystem("PopupSystem"):ShowToastWidgetByID(toast)
              return ChangeCharacterResultType.Fail_SystemStateForbidden
            end
          end
        end
      end
      return ChangeCharacterResultType.Fail_SystemStateForbidden
    end
    return ChangeCharacterResultType.Fail_SystemStateForbidden
  end
  canSwitchIn, forbiddenInfo = self:CanSwitchInCharacter(character_index)
  if canSwitchIn then
    if self:IsSwitchCooldownActive() then
      _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:ChangeCharacter in CD, can not change")
      return ChangeCharacterResultType.Fail_Cooldown
    end
    targetIndex = character_index - 1
    bSwitchSuccess = false
    bUpdateCurRoleIndex = true
    isOnlySurvivorSelfSwitch = isCurrentCharacter and self.RoleManager:IsInFight() and self.RoleManager:FindNextHealthyCharacterIndex(targetIndex) == -1
    if isOnlySurvivorSelfSwitch then
      _SP.Logger.LogWarn(string.format("[CurrentCharacterChangeRoleSkill] Sole-survivor self-switch is disabled: single-person chain skill removed. CharacterIndex=%d TargetIndex=%d", character_index, targetIndex))
    elseif _SP.GMSystem then
      if _SP.GMSystem.CoaxialTest_2Plus2Enabled then
        bSwitchSuccess = self.RoleManager:CoaxialTest_TryRequestSwitch2Plus2(targetIndex)
      elseif _SP.GMSystem then
        if _SP.GMSystem.CoaxialTest_NMEnabled then
          if _SP.GMSystem.CoaxialTest_SyncNMRoleModesToRoleManager then
            _SP.GMSystem:CoaxialTest_SyncNMRoleModesToRoleManager(self.RoleManager)
          end
          bBackstageOnly = _SP.GMSystem.CoaxialTest_IsNMRoleBackstageOnly and _SP.GMSystem:CoaxialTest_IsNMRoleBackstageOnly(character_index)
          bUpdateCurRoleIndex = not bBackstageOnly
          bSwitchSuccess = self.RoleManager:CoaxialTest_TryRequestSwitchNM(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
        elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
          bUpdateCurRoleIndex = false
          castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
          bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
        else
          bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
        end
      elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
        bUpdateCurRoleIndex = false
        castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
        bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
      else
        bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
      end
    elseif _SP.GMSystem then
      if _SP.GMSystem.CoaxialTest_NMEnabled then
        if _SP.GMSystem.CoaxialTest_SyncNMRoleModesToRoleManager then
          _SP.GMSystem:CoaxialTest_SyncNMRoleModesToRoleManager(self.RoleManager)
        end
        bBackstageOnly = _SP.GMSystem.CoaxialTest_IsNMRoleBackstageOnly and _SP.GMSystem:CoaxialTest_IsNMRoleBackstageOnly(character_index)
        bUpdateCurRoleIndex = not bBackstageOnly
        bSwitchSuccess = self.RoleManager:CoaxialTest_TryRequestSwitchNM(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
      elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
        bUpdateCurRoleIndex = false
        castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
        bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
      else
        bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
      end
    elseif self.RoleManager:GetPawnHasFreeSupportSkillWindow() then
      bUpdateCurRoleIndex = false
      castResult = self.RoleManager:TryCastRoguelikeSpecialSkill(targetIndex, _SP.TypeConversion.toUEVector(_SP.BaseType.FVector:new(0, 0, 0)))
      bSwitchSuccess = castResult == UE.ESPRoguelikeSpecialSkillCastResult.Success
    else
      bSwitchSuccess = self.RoleManager:TrySwitchCharacter(targetIndex, false)
    end
    if bSwitchSuccess then
      _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ChangeCharacter ChangeCharacter to index: %d", character_index)
      if bUpdateCurRoleIndex then
        self.curRoleIndex = character_index
      end
      self:_TriggerSwitchCD()
      return ChangeCharacterResultType.Success
    end
    _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ChangeCharacter TryChangeCharacter failed index: %d", character_index)
    return ChangeCharacterResultType.Fail_InValidState
  end
  self:ShowSwitchInForbiddenToast(forbiddenInfo)
  return ChangeCharacterResultType.Fail_SystemStateForbidden
end
function s_CSM_RoleManager_CharacterOperator:ChangeNextRole(bNext)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ChangeNextRole RoleManager is nil"))
    return
  end
  if self:IsSwitchCooldownActive() then
    return
  end
  local CharacterInfoFacadeSystem = UE.USPGameSystemManager.Get(_SP.OwningGameInstance):GetGameSystem(UE.USPCharacterInfoFacade.StaticClass())
  local bResult, CharacterNum = CharacterInfoFacadeSystem:GetCharacterRoleNumber()
  for i = 1, CharacterNum do
    local desiredIndex = self.curRoleIndex
    local desiredIndex_2
    if bNext then
      desiredIndex_2 = desiredIndex + i
    else
      desiredIndex_2 = desiredIndex - i
    end
    if CharacterNum < desiredIndex_2 then
      desiredIndex_2 = desiredIndex_2 - CharacterNum
    elseif desiredIndex_2 <= 0 then
      desiredIndex_2 = CharacterNum + desiredIndex_2
    end
    local canSwitchIn = self:CanSwitchInCharacter(desiredIndex_2)
    if canSwitchIn then
      if self.ParentSubModule.FunctionDispatcher:ChangeCharacter(desiredIndex_2) == ChangeCharacterResultType.Success then
        break
      end
    end
  end
end
function s_CSM_RoleManager_CharacterOperator:OnCoreTickFast(DeltaTime)
  local rawDeltaTime = DeltaTime
  if self.GlobalTimeModule then
    local DeltaTime_2 = DeltaTime * self.GlobalTimeModule:QueryCurrentDilationValue()
  end
  self:MarkCharacterTransformDirty()
  self:_TickSwitchCD(rawDeltaTime)
  if self.AutoStandUpTimer ~= nil then
    self.AutoStandUpTimer:TickEvent(rawDeltaTime)
  end
end
function s_CSM_RoleManager_CharacterOperator:CanExecuteTeamChange()
  if _SP.NetWork:IsNetMode() then
    local CurrentWorldState = _SP.WorldStateSystem:GetCurrentWorldState()
    if CurrentWorldState == UE.EWorldState.EWS_UISystem then
      return true
    end
    if CurrentWorldState == UE.EWorldState.EWS_Dialogue then
      return true
    end
    return false
  end
  return true
end
function s_CSM_RoleManager_CharacterOperator:ChangeCharacterTeam(tCharacterAttributeInfo)
  if self:GetSubModule().bIsActive then
    if self.RoleManager == nil then
      _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:tCharacterAttributeInfo RoleManager is nil"))
      return
    end
    local TArray = UE.TArray
    local SpawnAttributeArray = TArray(UE.FSP_AttributeInitDatas)
    local newCharacterInstIDMap = {}
    for _k0, CharacterInfo in ipairs(tCharacterAttributeInfo) do
      local PlayerAttributeData = self:GetNewCharacterData(CharacterInfo)
      SpawnAttributeArray:Add(PlayerAttributeData)
      newCharacterInstIDMap[CharacterInfo.InstID] = true
    end
    self:_RefreshCharacterAssembleSkinID()
    self.RoleManager:ChangeCharacterTeamFromLua(SpawnAttributeArray)
    self.currentCharacterInstIDMap = newCharacterInstIDMap
    return
  end
  _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:ChangeCharacterTeam SubModule is not active")
end
function s_CSM_RoleManager_CharacterOperator:GetNewCharacterData(CharacterData)
  local PlayerAttributeData = UE.FSP_AttributeInitDatas()
  PlayerAttributeData.InstID = CharacterData.InstID
  PlayerAttributeData.PawnID = CharacterData.PawnID
  PlayerAttributeData.CharacterID = CharacterData.CharacterID
  PlayerAttributeData.Level = CharacterData.Level
  local AllAttribute = UE.TArray(UE.FSP_AttributeInitData)
  for _k0, AttributeData in pairs(CharacterData.InitDatas) do
    local SPAttributeInitData = UE.FSP_AttributeInitData()
    SPAttributeInitData.AttributeType = AttributeData.AttributeType
    SPAttributeInitData.BaseValue = AttributeData.BaseValue
    SPAttributeInitData.BaseValue_Extra = AttributeData.BaseValue_Extra
    SPAttributeInitData.InitValue = AttributeData.InitValue
    SPAttributeInitData.ModValue_Add = AttributeData.ModValue_Add
    SPAttributeInitData.ModValue_Multi = AttributeData.ModValue_Multi
    AllAttribute:Add(SPAttributeInitData)
  end
  PlayerAttributeData.InitData = AllAttribute
  PlayerAttributeData.SkillGrowthAttributeDatas = BuildSkillGrowthAttributeDataArray(CharacterData.skillGrowthData)
  return PlayerAttributeData
end
function s_CSM_RoleManager_CharacterOperator:SetCharacterTransform(In_Transform)
  self.characterTransform = In_Transform
end
function s_CSM_RoleManager_CharacterOperator:RequestObserveGameEffectPreload(gameEffectID)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:RequestObserveGameEffectPreload RoleManager is nil"))
    return
  end
  if gameEffectID then
    if gameEffectID <= 0 then
      return
    end
    self.RoleManager:RequestObserveGameEffectPreload(gameEffectID)
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:PlayCommonGameEffect(gameEffectID)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:PlayCommonGameEffect RoleManager is nil"))
    return
  end
  return self.RoleManager:PlayCommonGameEffect(gameEffectID)
end
function s_CSM_RoleManager_CharacterOperator:ExitFocus()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ExitFocus RoleManager is nil"))
    return
  end
  self.RoleManager:TryExitFocus()
end
function s_CSM_RoleManager_CharacterOperator:ExitActionState(bIsThrowOut)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ExitAction RoleManager is nil"))
    return
  end
  self.RoleManager:TryExitActionState(bIsThrowOut)
end
function s_CSM_RoleManager_CharacterOperator:RequestAbsorb(EnterDuration, AppearDuration)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ExitAction RoleManager is nil"))
    return
  end
  self.RoleManager:TryRequestAbsorb(EnterDuration, AppearDuration)
end
function s_CSM_RoleManager_CharacterOperator:OnEnterWorldState(fromState, toState)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:OnEnterWorldState RoleManager is nil"))
    return
  end
  if UE.EWorldState.EWS_Fight == toState.EWS then
    _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:OnEnterWorldState Fight")
    self:OnEnterBattle_CollectBattleInitData()
  end
  if toState.EWS == UE.EWorldState.EWS_Die then
    self.RoleManager:ReleaseAllCharacterAffix()
  end
  if UE.EWorldState.EWS_PostFight == toState.EWS then
    self:OnPostFight_ClearBattleSystemData()
  end
  if UE.EWorldState.EWS_Normal == toState.EWS then
    self:RealPlayHealEffect()
  end
end
function s_CSM_RoleManager_CharacterOperator:OnLeaveWorldState(fromState, toState)
end
function s_CSM_RoleManager_CharacterOperator:UpdateCachedCharacterTransform()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:UpdateCachedCharacterTransform RoleManager is nil"))
    return
  end
  local _v0 = self.CachedCharacterLocation
  local _v1 = self.CachedCharacterLocation
  local _v2 = self.CachedCharacterLocation
  local _v3, _v4, _v5 = self.RoleManager:GetCharacterLocation_CPP()
  _v2.z = _v5
  _v1.y = _v4
  _v0.x = _v3
  local _v6 = self.CachedCharacterRotation
  local _v7 = self.CachedCharacterRotation
  local _v8 = self.CachedCharacterRotation
  local _v9, _v10, _v11 = self.RoleManager:GetCharacterRotation_CPP()
  _v8.roll = _v11
  _v7.yaw = _v10
  _v6.pitch = _v9
  local _v12 = self.CachedCharacterDirection
  local _v13 = self.CachedCharacterDirection
  local _v14 = self.CachedCharacterDirection
  local _v15, _v16, _v17 = self.RoleManager:GetCharacterDirection_CPP()
  _v14.z = _v17
  _v13.y = _v16
  _v12.x = _v15
  self.bCharacterTransformValid = true
end
function s_CSM_RoleManager_CharacterOperator:MarkCharacterTransformDirty()
  self.bCharacterTransformValid = false
end
function s_CSM_RoleManager_CharacterOperator:GetCharacterTransform()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:GetCharacterTransform RoleManager is nil"))
    return
  end
  return self.RoleManager:Sq_GetCurrentCharacterTransform()
end
function s_CSM_RoleManager_CharacterOperator:UpdateElementInfo()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:UpdateElementInfo RoleManager is nil"))
    return
  end
  local battleAttributeModule = self:GetOtherSubModule("BattleAttribute")
  if battleAttributeModule then
    local battleAttributeSystem = battleAttributeModule:GetSubModuleSystem("MainData")
    if battleAttributeSystem then
      if battleAttributeSystem.GetPlayerOverrideAttributeList then
        local needUpdateAttribute = {}
        for instID, _v0 in pairs(self.currentCharacterInstIDMap) do
          needUpdateAttribute[#needUpdateAttribute + 1] = battleAttributeSystem:GetPlayerOverrideAttributeList(instID)
        end
        local elementInfo = battleAttributeSystem:GetElementAttributeData()
        local translatedElementInfo = self:TranslateElementInfo(elementInfo)
        self.RoleManager:UpdateElementInfo(translatedElementInfo)
        return
      end
      _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:UpdateElementInfo battleAttributeSystem.GetPlayerOverrideAttributeLis is nil"))
      return
    end
    _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:UpdateElementInfo battleAttributeSystem is nil"))
    return
  end
  _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:UpdateElementInfo battleAttributeModule is nil"))
end
function s_CSM_RoleManager_CharacterOperator:GetAffixIDsFromElementState(inst_id)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:GetAffixIDsFromElementState RoleManager is nil"))
    return
  end
  local luaArray = {}
  local ids = self.RoleManager:GetAffixIDsFromElementState()
  for i = 1, ids:Num() do
    luaArray[#luaArray + 1] = ids:Get(i)
  end
  return luaArray
end
function s_CSM_RoleManager_CharacterOperator:TranslateElementInfo(needUpdateElementInfo)
  local TArray = UE.TArray
  local elementAttributeInfo = UE.FSPElementAttributeInitInfo()
  local instIDList = TArray(UE.int64)
  local liquidList = TArray(UE.float)
  if needUpdateElementInfo then
    if needUpdateElementInfo.CharacterTemporaryLiquid then
      for _k0, liquidInfo in ipairs(needUpdateElementInfo.CharacterTemporaryLiquid) do
        instIDList:Add(liquidInfo.chara_uid)
        liquidList:Add(liquidInfo.value)
      end
    end
  end
  elementAttributeInfo.CharacterInstIDList = instIDList
  elementAttributeInfo.TemporaryLiquidList = liquidList
  return elementAttributeInfo
end
function s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterInstIDMap()
  return self.currentCharacterInstIDMap
end
function s_CSM_RoleManager_CharacterOperator:ActivateExposeCameraAdditive()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ActivateExposeCameraAdditive RoleManager is nil"))
    return
  end
  return self.RoleManager:ActivateExposeCameraAdditive()
end
function s_CSM_RoleManager_CharacterOperator:DeactivateExposeCameraAdditive()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:DeactivateExposeCameraAdditive RoleManager is nil"))
    return
  end
  return self.RoleManager:DeactivateExposeCameraAdditive()
end
function s_CSM_RoleManager_CharacterOperator:PlayExposeGameEffect(InGEID)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:PlayExposeGameEffect RoleManager is nil"))
    return
  end
  return self.RoleManager:PlayExposeGameEffect(InGEID)
end
function s_CSM_RoleManager_CharacterOperator:StartExpose()
  self:ActivateExposeCameraAdditive()
end
function s_CSM_RoleManager_CharacterOperator:ExitExpose()
  self.RoleManager:DeactivateExposeCameraAdditive()
end
function s_CSM_RoleManager_CharacterOperator:IsGettingUpFromSavePoint()
  return self.RoleManager:IsGettingUpFromSavePoint()
end
function s_CSM_RoleManager_CharacterOperator:PlayerGetUpFromSavePoint(GEID)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:PlayerGetUpFromSavePoint RoleManager is nil"))
    return
  end
  _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:PlayerGetUpFromSavePoint, GEID: %d", GEID)
  self.RoleManager:PlayerGetUpFromSavePoint(GEID)
end
function s_CSM_RoleManager_CharacterOperator:RequestAutoStandUp(SpawnTransform)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn("[RoleManager][AutoStandUp] s_CSM_RoleManager_CharacterOperator:RequestAutoStandUp, RoleManager is nil")
    return false
  end
  if SpawnTransform == nil then
    _SP.Logger.LogWarn("[RoleManager][AutoStandUp] s_CSM_RoleManager_CharacterOperator:RequestAutoStandUp, SpawnTransform is nil")
    return false
  end
  self.RoleManager:TryRequestSitChair(SpawnTransform, true)
  _SP.Logger.LogWithGFrameNumber("[RoleManager][AutoStandUp] RequestAutoStandUp: TryRequestSitChair")
  return true
end
function s_CSM_RoleManager_CharacterOperator:TryExitSitChair()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn("[RoleManager][AutoStandUp] s_CSM_RoleManager_CharacterOperator:TryExitSitChair, RoleManager is nil")
    return
  end
  self.RoleManager:TryExitSitChair()
  _SP.Logger.LogWithGFrameNumber("[RoleManager][AutoStandUp] s_CSM_RoleManager_CharacterOperator:TryExitSitChair: TryExitSitChair")
end
function s_CSM_RoleManager_CharacterOperator:TryPlayerAssassinate(AttackerAnchor)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:TryPlayerAssassinate RoleManager is nil")
    return false
  end
  return self.RoleManager:TryPlayerAssassinate(AttackerAnchor)
end
function s_CSM_RoleManager_CharacterOperator:RequestExtraPSMLoad(PSMName)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:RequestExtraPSMLoad RoleManager is nil")
    return nil
  end
  return self.RoleManager:RequestExtraPSMLoad(PSMName)
end
function s_CSM_RoleManager_CharacterOperator:RequestExtraPSMUnLoad(PSMName)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:RequestExtraPSMUnLoad RoleManager is nil")
    return
  end
  self.RoleManager:RequestExtraPSMUnLoad(PSMName)
end
function s_CSM_RoleManager_CharacterOperator:WasExtraPSMLoadCompleted(PSMName)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:WasExtraPSMLoadCompleted RoleManager is nil")
    return false
  end
  return self.RoleManager:WasExtraPSMLoadCompleted(PSMName)
end
function s_CSM_RoleManager_CharacterOperator:GetActivatedExtraPSMName()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:GetActivatedExtraPSMName RoleManager is nil")
    return nil
  end
  return self.RoleManager:GetActivatedExtraPSMName()
end
function s_CSM_RoleManager_CharacterOperator:RequestExtraPSMLoadForCharacter(CharacterID, PSMName)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:RequestExtraPSMLoadForCharacter RoleManager is nil")
    return nil
  end
  return self.RoleManager:RequestExtraPSMLoadForCharacter(CharacterID, PSMName)
end
function s_CSM_RoleManager_CharacterOperator:RequestExtraPSMUnLoadForCharacter(CharacterID, PSMName)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:RequestExtraPSMUnLoadForCharacter RoleManager is nil")
    return
  end
  self.RoleManager:RequestExtraPSMUnLoadForCharacter(CharacterID, PSMName)
end
function s_CSM_RoleManager_CharacterOperator:GetRoleOuterState()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:GetRoleOuterState RoleManager is nil")
    return nil
  end
  return self.RoleManager:GetRoleOuterState()
end
function s_CSM_RoleManager_CharacterOperator:GetFunctionState(InState)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:GetFunctionState RoleManager is nil")
    return false
  end
  return self.RoleManager:GetFunctionState(InState)
end
function s_CSM_RoleManager_CharacterOperator:IsRoleManagerReady()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:IsRoleManagerReady RoleManager is nil")
    return false
  end
  return self.RoleManager:IsRoleManagerReady()
end
function s_CSM_RoleManager_CharacterOperator:IsRoleManagerFsmActivate()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:IsRoleManagerFsmActivate RoleManager is nil")
    return false
  end
  return self.RoleManager:IsRoleManagerFsmActivate()
end
function s_CSM_RoleManager_CharacterOperator:TryTeamDie(InIsTeamDie)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:TryTeamDie RoleManager is nil")
    return false
  end
  return self.RoleManager:TryTeamDie(InIsTeamDie)
end
function s_CSM_RoleManager_CharacterOperator:TryPlayerEnterSneak()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:TryPlayerEnterSneak RoleManager is nil")
    return false
  end
  return self.RoleManager:TryPlayerEnterSneak()
end
function s_CSM_RoleManager_CharacterOperator:TryPlayerExitSneak()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:TryPlayerExitSneak RoleManager is nil")
    return false
  end
  return self.RoleManager:TryPlayerExitSneak()
end
function s_CSM_RoleManager_CharacterOperator:TrySwitchToProtagonist()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:TrySwitchToProtagonist RoleManager is nil")
    return false
  end
  local bPlaySwitchGE = true
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule then
    bPlaySwitchGE = not PlayerDetailDataModule:IsActiveCharacterMain()
  end
  return self.RoleManager:TrySwitchToProtagonist(bPlaySwitchGE)
end
function s_CSM_RoleManager_CharacterOperator:TrySwitchOutProtagonist()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:TrySwitchOutProtagonist RoleManager is nil")
    return false
  end
  return self.RoleManager:TrySwitchOutProtagonist()
end
function s_CSM_RoleManager_CharacterOperator:EnterInteract()
  _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:EnterInteract")
  return self.RoleManager:TryEnterInteract()
end
function s_CSM_RoleManager_CharacterOperator:ExitInteract()
  _SP.Logger.Log("s_CSM_RoleManager_CharacterOperator:ExitInteract")
  return self.RoleManager:TryExitInteract()
end
function s_CSM_RoleManager_CharacterOperator:PreloadGameEffects(GEIDs)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:PreloadGameEffects RoleManager is nil"))
    return
  end
  local EffectIDArray = UE.TArray(0)
  for _k0, GEID in pairs(GEIDs) do
    EffectIDArray:Add(GEID)
  end
  local RequestedHandles = UE.TArray(0)
  local RequestedHandles_2 = self.RoleManager:PreloadGameEffects(EffectIDArray, UE.ESPGameEffectCallType.SPGECall_RoleManager_NPCExpose)
  return _SP.TypeConversion.toLuaTArray(RequestedHandles_2)
end
function s_CSM_RoleManager_CharacterOperator:UnloadGameEffects(PreloadHandles)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:UnloadGameEffects RoleManager is nil"))
    return
  end
  local PreloadHandleArray = UE.TArray(0)
  for _k0, handle in ipairs(PreloadHandles) do
    PreloadHandleArray:Add(handle)
  end
  self.RoleManager:UnloadGameEffects(PreloadHandleArray)
end
function s_CSM_RoleManager_CharacterOperator:PlayHealEffect()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:PlayHealEffect: RoleManager is nil")
    return
  end
  if self.HealEffectFlag then
    return
  end
  self.HealEffectFlag = true
  if self.HealEffectHandle == nil then
    local EffectIDArray = UE.TArray(0)
    EffectIDArray:Add(self.SubModuleConfig.HPIncreaseEffectID)
    self.HealEffectHandle = self.RoleManager:PreloadGameEffects(EffectIDArray, UE.ESPGameEffectCallType.SPGECall_Lua_HealEffect)
  end
  if _SP.WorldStateSystem:GetCurrentWorldState() == UE.EWorldState.EWS_Normal then
    self:RealPlayHealEffect()
  elseif _SP.WorldStateSystem:GetCurrentWorldState() == UE.EWorldState.EWS_Interactive then
    self:RealPlayHealEffect()
  end
end
function s_CSM_RoleManager_CharacterOperator:RealPlayHealEffect()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:RealPlayHealEffect RoleManager is nil")
    return
  end
  if self.HealEffectFlag then
    self.HealEffectFlag = false
    self.RoleManager:PlayCommonGameEffect(self.SubModuleConfig.HPIncreaseEffectID)
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:SetFootprintPuddleEffectEnable(bEnable)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:SetFootprintPuddleEffectEnable RoleManager is nil"))
    return
  end
  self.RoleManager:SetFootprintPuddleEffectEnable(bEnable)
end
function s_CSM_RoleManager_CharacterOperator:IsCharacterInNormalLocomotion()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:IsCharacterInNormalLocomotion RoleManager is nil"))
    return false
  end
  return self.RoleManager:Qm_IsCharacterInNormalLocomotion()
end
function s_CSM_RoleManager_CharacterOperator:InitTeamCharacterAttributes()
  local battleAttributeModule = self:GetOtherSubModule("BattleAttribute")
  if battleAttributeModule then
    local battleAttributeSystem = battleAttributeModule:GetSubModuleSystem("MainData")
    if battleAttributeSystem then
      if battleAttributeSystem.GetPlayerOverrideAttributeList then
        local needUpdateAttribute = {}
        for instID, _v0 in pairs(self.currentCharacterInstIDMap) do
          needUpdateAttribute[#needUpdateAttribute + 1] = battleAttributeSystem:GetPlayerOverrideAttributeList(instID)
        end
        local elementInfo = battleAttributeSystem:GetElementAttributeData()
        local translatedElementInfo = self:TranslateElementInfo(elementInfo)
        local TArray = UE.TArray
        local SpawnAttributeArray = TArray(UE.FSP_AttributeInitDatas)
        for _k0, CharacterData in ipairs(needUpdateAttribute) do
          local PlayerAttributeData = self:GetNewCharacterData(CharacterData)
          SpawnAttributeArray:Add(PlayerAttributeData)
        end
        self.RoleManager:UpdateTeamAttribute(SpawnAttributeArray, translatedElementInfo)
        return
      end
      _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:OnEnterWorldState battleAttributeSystem.GetPlayerOverrideAttributeLis is nil"))
      return
    end
    _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:OnEnterWorldState battleAttributeSystem is nil"))
    return
  end
  _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:OnEnterWorldState battleAttributeModule is nil"))
end
function s_CSM_RoleManager_CharacterOperator:UpdateCharacterAttributes(inst_id, attribute_data_map, attribute_source)
  _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:UpdateCharacterAttributes: inst_id: %s, attribute_source: %s", tostring(inst_id), tostring(attribute_source))
  local override_attribute_data_array = UE.TArray(UE.FSP_AttributeOverrideData)
  for _k0, attribute_data in pairs(attribute_data_map) do
    local override_attribute_data = UE.FSP_AttributeOverrideData()
    override_attribute_data.AttributeType = attribute_data.Attr_Enum
    override_attribute_data.InitValue = attribute_data.BaseValue_NoRatio
    override_attribute_data.DefaultMod_Additive = attribute_data.ExtraValue_Add_NoRatio
    override_attribute_data.DefaultMod_Multi = attribute_data.ExtraValue_Multi_NoRatio
    override_attribute_data_array:Add(override_attribute_data)
  end
  local override_attribute_set = UE.FSP_AttributeOverrideDataSet()
  override_attribute_set.AttributeOverrideDataList = override_attribute_data_array
  local character_attribute_data = UE.FSP_PlayerAttributeOverrideData()
  character_attribute_data.InstID = inst_id
  character_attribute_data.AttributeOverrideDataSet = override_attribute_set
  local attribute_override_array = UE.TArray(UE.FSP_PlayerAttributeOverrideData)
  attribute_override_array:Add(character_attribute_data)
  local _v0 = self.RoleManager
  _v0:UpdateTeamAttribute_Override(attribute_override_array, attribute_source or "Unknown")
end
function s_CSM_RoleManager_CharacterOperator:UpdateTrainingAttributes(inst_id)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:UpdateTrainingAttributes RoleManager is nil")
    return false
  end
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:UpdateTrainingAttributes PlayerDetailDataModule is nil")
    return false
  end
  if PlayerDetailDataModule:IsCharacterInCurrentTeam(inst_id) then
    local level = PlayerDetailDataModule:GetCharacterLevel(inst_id)
    local skill_data_list = PlayerDetailDataModule:GetCharacterSkillDataForBattle(inst_id)
    if skill_data_list == nil then
      _SP.Logger.LogError(string.format("s_CSM_RoleManager_CharacterOperator:UpdateTrainingAttributes skill data is nil, inst_id: %s", tostring(inst_id)))
      return false
    end
    local training_attribute_data = UE.FSP_PlayerTrainingAttributeData()
    training_attribute_data.InstID = inst_id
    training_attribute_data.Level = level
    training_attribute_data.SkillGrowthAttributeDatas = BuildSkillGrowthAttributeDataArray(skill_data_list)
    training_attribute_data.bReplaceSkillGrowthAttributeDatas = true
    local training_attribute_data_array = UE.TArray(UE.FSP_PlayerTrainingAttributeData)
    training_attribute_data_array:Add(training_attribute_data)
    self.RoleManager:UpdateTrainingAttributes(training_attribute_data_array)
    return true
  end
  return false
end
function s_CSM_RoleManager_CharacterOperator:InitCharacterAffix()
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule then
    local TeamData = PlayerDetailDataModule:GetSubModuleSystem("TeamData")
    if TeamData then
      local AffixSubModule = self:GetOtherSubModule("Affix")
      if AffixSubModule then
        local UEAffixInitDataArray = UE.TArray(UE.FSPAffixInitData())
        local UEAffixInitData = UE.FSPAffixInitData()
        local InstIDList_TArray = self.RoleManager:Qm_GetCurrentTeamCharacterInstIDs()
        local CurrentTeamCharacterInstIDs = {}
        for i = 1, InstIDList_TArray:Num() do
          local instID = InstIDList_TArray:Get(i)
          if instID ~= 0 then
            CurrentTeamCharacterInstIDs[#CurrentTeamCharacterInstIDs + 1] = instID
          end
        end
        local CharacterAffixIDs = AffixSubModule:CollectAffixByCharacterInstID(CurrentTeamCharacterInstIDs)
        for characterID, _v0 in pairs(CharacterAffixIDs) do
          if characterID == 0 then
            CharacterAffixIDs[characterID] = nil
          end
        end
        for instID_2, AffixIDs in pairs(CharacterAffixIDs) do
          local UEAffixIDArray = UE.TArray(0)
          for _k0, affixID in ipairs(AffixIDs) do
            UEAffixIDArray:Add(affixID)
          end
          UEAffixInitData.InstID = instID_2
          UEAffixInitData.AffixIDs = UEAffixIDArray
          UEAffixInitDataArray:Add(UEAffixInitData)
        end
        self.RoleManager:InitCharacterAffix(UEAffixInitDataArray)
        return
      end
      _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:InitCharacterAffix AffixSubModule is nil, won't load any affixes."))
      return
    end
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : TeamDataSystem is nil")
    return
  end
  _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : PlayerDetailDataModule is nil")
end
function s_CSM_RoleManager_CharacterOperator:TeleportCurrentCharacter(TargetTransform, bIsFeetBase, CameraResetMode)
  if CameraResetMode == nil then
    CameraResetMode = UE.ECameraResetMode.ResetAndClearBlend
  end
  self.RoleManager:TeleportCurrentCharacter(TargetTransform, bIsFeetBase, CameraResetMode, false)
  self:MarkCharacterTransformDirty()
end
function s_CSM_RoleManager_CharacterOperator:ForceChangeCharacter(index, bSilenceSwitch)
  if bSilenceSwitch == nil then
    bSilenceSwitch = true
  end
  if self.RoleManager then
    _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ForceChangeCharacter index = %d, bSilenceSwitch = %s", index, tostring(bSilenceSwitch))
    self.RoleManager:ForceSwitchCharacter(index - 1, bSilenceSwitch)
  end
end
function s_CSM_RoleManager_CharacterOperator:DisableAllInputAction(bDisable)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:DisableAllInputAction RoleManager is nil"))
    return
  end
  self.RoleManager:DisableAllInputAction(bDisable)
end
function s_CSM_RoleManager_CharacterOperator:DisableAllInputActionExceptMove(bDisable)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:DisableAllInputActionExceptMove RoleManager is nil"))
    return
  end
  self.RoleManager:DisableAllInputActionExceptMove(bDisable)
end
function s_CSM_RoleManager_CharacterOperator:ShowHideCurrentCharacter(bShow)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ShowHideCurrentCharacter RoleManager is nil"))
    return
  end
  self.RoleManager:SetCurrentCharacterHideInGame(not bShow)
end
function s_CSM_RoleManager_CharacterOperator:ShowHideFirstMonster(bShow)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ShowHideFirstMonster RoleManager is nil"))
    return
  end
  self.RoleManager:ShowHideFirstMonster(bShow)
end
function s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig(field_name)
  local npcEnterBattle = self:GetOtherSubModule("NPCEnterBattle")
  local configReader = npcEnterBattle and npcEnterBattle:GetSubModuleSystem("ConfigReader")
  local PlayerDetailDataModule, character_data, configID, pawnSkinID
  if configReader then
    if configReader.GetCurrentCharacterEEBConfig then
      local currentConfig = configReader:GetCurrentCharacterEEBConfig()
      if currentConfig then
        return currentConfig[field_name]
      end
      PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
      if PlayerDetailDataModule == nil then
        _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig: PlayerDetailDataModule not found !")
        return
      end
      character_data = PlayerDetailDataModule:GetCharacterData(self:GetCurRoleID())
      if character_data == nil then
        _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig: Character data not found by character id = %s !", tostring(self:GetCurRoleID()))
        return
      end
      configID = character_data.character_id
      pawnSkinID = PlayerDetailDataModule:GetCharacterPawnSkinID(character_data.skin_id)
      if pawnSkinID ~= nil then
        if pawnSkinID ~= PlayerDetailDataModule.SubModuleConfig.SP_CHARACTER_DEFAULT_SKIN_ID then
          configID = pawnSkinID
        end
      end
      return self:GetEnterExitBattleConfig(configID, field_name)
    end
    PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
    if PlayerDetailDataModule == nil then
      _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig: PlayerDetailDataModule not found !")
      return
    end
    character_data = PlayerDetailDataModule:GetCharacterData(self:GetCurRoleID())
    if character_data == nil then
      _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig: Character data not found by character id = %s !", tostring(self:GetCurRoleID()))
      return
    end
    configID = character_data.character_id
    pawnSkinID = PlayerDetailDataModule:GetCharacterPawnSkinID(character_data.skin_id)
    if pawnSkinID ~= nil then
      if pawnSkinID ~= PlayerDetailDataModule.SubModuleConfig.SP_CHARACTER_DEFAULT_SKIN_ID then
        configID = pawnSkinID
      end
    end
    return self:GetEnterExitBattleConfig(configID, field_name)
  end
  PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule == nil then
    _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig: PlayerDetailDataModule not found !")
    return
  end
  character_data = PlayerDetailDataModule:GetCharacterData(self:GetCurRoleID())
  if character_data == nil then
    _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterEnterExitBattleConfig: Character data not found by character id = %s !", tostring(self:GetCurRoleID()))
    return
  end
  configID = character_data.character_id
  pawnSkinID = PlayerDetailDataModule:GetCharacterPawnSkinID(character_data.skin_id)
  if pawnSkinID ~= nil then
    if pawnSkinID ~= PlayerDetailDataModule.SubModuleConfig.SP_CHARACTER_DEFAULT_SKIN_ID then
      configID = pawnSkinID
    end
  end
  return self:GetEnterExitBattleConfig(configID, field_name)
end
function s_CSM_RoleManager_CharacterOperator:OnActiveCharacterChange(bSwitchTeam)
  self:RefreshEnterExitBattleEffect()
end
function s_CSM_RoleManager_CharacterOperator:RefreshEnterExitBattleEffect()
  local PDDModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PDDModule then
    local TeamData = PDDModule:GetSubModuleSystem("TeamData")
    if TeamData then
      local currentCharacterInstIDs = TeamData:GetCurrentTeamCharacterIDs()
      if currentCharacterInstIDs then
        local currentCharacterInstIDMap = {}
        for _k0, instID in pairs(currentCharacterInstIDs) do
          if instID ~= 0 then
            currentCharacterInstIDMap[instID] = true
          end
        end
        for _k1, instID_2 in pairs(currentCharacterInstIDs) do
          if instID_2 ~= 0 then
            self:PreloadEnterExitBattleEffect(instID_2)
          end
        end
        self:UnloadInvalidEnterExitBattleEffect(currentCharacterInstIDs)
        return
      end
      _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : currentCharacterInstIDs is nil")
      return
    end
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : TeamDataSystem is nil")
    return
  end
  _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator : PlayerDetailDataModule is nil")
end
function s_CSM_RoleManager_CharacterOperator:PreloadEnterExitBattleEffect(inst_id)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:PreloadEnterExitBattleEffect RoleManager is nil"))
    return
  end
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule then
    local character_data = PlayerDetailDataModule:GetCharacterData(inst_id)
    if character_data == nil then
      _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:PreloadEnterExitBattleEffect: Character data not found by inst id = %s", tostring(inst_id))
      return
    end
    local preLoadID = character_data.character_id
    local pawnSkinID = PlayerDetailDataModule:GetCharacterPawnSkinID(character_data.skin_id)
    if pawnSkinID ~= PlayerDetailDataModule.SubModuleConfig.SP_CHARACTER_DEFAULT_SKIN_ID then
      preLoadID = pawnSkinID
    end
    local NPCEBModule = self:GetOtherSubModule("NPCEnterBattle")
    if NPCEBModule then
      local configReader = NPCEBModule:GetSubModuleSystem("ConfigReader")
      if configReader then
        if configReader.GetCharacterEEBConfigID then
          preLoadID = configReader:GetCharacterEEBConfigID(preLoadID)
        end
      end
      local UE_GESet = NPCEBModule:GetCharacterEnterExitBattleGEs(preLoadID)
      self.RoleManager:RequestPreloadEnterExitBattleGE(preLoadID, UE_GESet)
      return true
    end
    return false
  end
  _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:PreloadEnterExitBattleEffect: PlayerDetailDataModule is nil")
end
function s_CSM_RoleManager_CharacterOperator:UnloadInvalidEnterExitBattleEffect(currentCharacterInstIDs)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:UnloadInvalidEnterExitBattleEffect RoleManager is nil"))
    return
  end
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule then
    local characterIDOrSkinIDArray = UE.TArray(UE.int32)
    for _k0, instID in pairs(currentCharacterInstIDs) do
      if instID ~= 0 then
        local character_data = PlayerDetailDataModule:GetCharacterData(instID)
        if character_data == nil then
          _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:UnloadInvalidEnterExitBattleEffect: Character data not found by inst id = %s", tostring(instID))
        else
          local resCharacterIDOrSkinID = character_data.character_id
          local pawnSkinID = PlayerDetailDataModule:GetCharacterPawnSkinID(character_data.skin_id)
          if pawnSkinID ~= PlayerDetailDataModule.SubModuleConfig.SP_CHARACTER_DEFAULT_SKIN_ID then
            resCharacterIDOrSkinID = pawnSkinID
          end
          local NPCEBModule = self:GetOtherSubModule("NPCEnterBattle")
          local configReader = NPCEBModule and NPCEBModule:GetSubModuleSystem("ConfigReader")
          if configReader then
            if configReader.GetCharacterEEBConfigID then
              resCharacterIDOrSkinID = configReader:GetCharacterEEBConfigID(resCharacterIDOrSkinID)
            end
          end
          characterIDOrSkinIDArray:Add(resCharacterIDOrSkinID)
        end
      end
    end
    self.RoleManager:RequestUnloadInvalidEnterExitBattleGE(characterIDOrSkinIDArray)
    return
  end
  _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:UnloadInvalidEnterExitBattleEffect: PlayerDetailDataModule is nil")
end
function s_CSM_RoleManager_CharacterOperator:GetEnterExitBattleConfig(character_id, field_name)
  local npcEnterBattle = self:GetOtherSubModule("NPCEnterBattle")
  local configReader = npcEnterBattle and npcEnterBattle:GetSubModuleSystem("ConfigReader")
  local rowConfig
  if configReader then
    if configReader.GetCharacterEEBConfigByFieldName then
      local configValue = configReader:GetCharacterEEBConfigByFieldName(character_id, field_name)
      if configValue == nil then
        if self.EnterExitBattleTable == nil then
          self.EnterExitBattleTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_CharacterEnterExitBattleTable)
        end
        if self.EnterExitBattleTable == nil then
          _SP.Logger.LogCfgError("C_CharacterEnterExitBattleTable", nil, nil, "s_CSM_RoleManager_CharacterOperator:GetEnterExitBattleConfig EnterExitBattleTable is nil")
          return
        end
        rowConfig = self.EnterExitBattleTable[character_id]
        if rowConfig == nil then
          return
        end
        return rowConfig[field_name]
      end
      return configValue
    end
    if self.EnterExitBattleTable == nil then
      self.EnterExitBattleTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_CharacterEnterExitBattleTable)
    end
    if self.EnterExitBattleTable == nil then
      _SP.Logger.LogCfgError("C_CharacterEnterExitBattleTable", nil, nil, "s_CSM_RoleManager_CharacterOperator:GetEnterExitBattleConfig EnterExitBattleTable is nil")
      return
    end
    rowConfig = self.EnterExitBattleTable[character_id]
    if rowConfig == nil then
      return
    end
    return rowConfig[field_name]
  end
  if self.EnterExitBattleTable == nil then
    self.EnterExitBattleTable = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.C_CharacterEnterExitBattleTable)
  end
  if self.EnterExitBattleTable == nil then
    _SP.Logger.LogCfgError("C_CharacterEnterExitBattleTable", nil, nil, "s_CSM_RoleManager_CharacterOperator:GetEnterExitBattleConfig EnterExitBattleTable is nil")
    return
  end
  rowConfig = self.EnterExitBattleTable[character_id]
  if rowConfig == nil then
    return
  end
  return rowConfig[field_name]
end
function s_CSM_RoleManager_CharacterOperator:SetCharacterInFightOverrideFlag(isInFight, bShouldChangeWeaponAppearance, bPlayEquipOnPSEffect, bPlayLastWeaponUnEquipPSEffect, bOverridePawnMat)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:SetCurrentCharacterToBattleState RoleManager is nil"))
    return
  end
  self.RoleManager:SetCharacterInFightOverrideFlag(isInFight, bShouldChangeWeaponAppearance, bPlayEquipOnPSEffect, bPlayLastWeaponUnEquipPSEffect, bOverridePawnMat)
end
function s_CSM_RoleManager_CharacterOperator:ResetCharacterInFightOverrideFlag()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ResetCharacterInFightOverrideFlag RoleManager is nil"))
    return
  end
  self.RoleManager:ResetCharacterInFightOverrideFlag()
end
function s_CSM_RoleManager_CharacterOperator:RequestCapture(InCaptureTargetID, InEnterDuration, InAppearDuration)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:RequestCapture RoleManager is nil"))
    return
  end
  self.RoleManager:TryRequestCapture(InCaptureTargetID, InEnterDuration, InAppearDuration)
end
function s_CSM_RoleManager_CharacterOperator:RequestCaptureFocus(InCaptureTargetID, InEnterDuration, InAppearDuration, InFocusPoint)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:RequestCaptureFocus RoleManager is nil"))
    return
  end
  self.RoleManager:TryRequestCaptureFocus(InCaptureTargetID, InEnterDuration, InAppearDuration, InFocusPoint)
end
function s_CSM_RoleManager_CharacterOperator:ExitCaptureFocus()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ExitCaptureFocus RoleManager is nil"))
    return
  end
  self.RoleManager:TryExitCaptureFocus()
end
function s_CSM_RoleManager_CharacterOperator:RequestLantern(In_Name, FXEnterDuration, FXAppearDuration, MeshEnterDuration)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:RequestLantern RoleManager is nil"))
    return false
  end
  return self.RoleManager:TryRequestLantern(In_Name, FXEnterDuration, FXAppearDuration, MeshEnterDuration) == true
end
function s_CSM_RoleManager_CharacterOperator:ExitLantern(In_Name, bLanternForceExit, FXExitDuration, FXDissolveTime, MeshExitDuration)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:ExitLantern RoleManager is nil"))
    return
  end
  self.RoleManager:TryExitLantern(In_Name, bLanternForceExit, FXExitDuration, FXDissolveTime, MeshExitDuration)
end
function s_CSM_RoleManager_CharacterOperator:RequestFocus()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:RequestFocus RoleManager is nil"))
    return
  end
  return self.RoleManager:TryRequestFocus()
end
function s_CSM_RoleManager_CharacterOperator:PlayNPCBeExposedGameEffect(GameEffectID, NPCInstanceID)
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:PlayNPCBeExposedGameEffect RoleManager is nil"))
    return
  end
  if NPCInstanceID then
    if NPCInstanceID <= 0 then
      return
    end
    if GameEffectID then
      if GameEffectID <= 0 then
        return
      end
      self.RoleManager:PlayNPCBeExposedGameEffect(GameEffectID, NPCInstanceID)
      return
    end
    return
  end
end
function s_CSM_RoleManager_CharacterOperator:StopNPCBeExposedGameEffect()
  if self.RoleManager == nil then
    _SP.Logger.LogWarn(string.format("s_CSM_RoleManager_CharacterOperator:StopNPCBeExposedGameEffect RoleManager is nil"))
    return
  end
  self.RoleManager:StopNPCBeExposedGameEffect()
end
function s_CSM_RoleManager_CharacterOperator:GetCameraLocationRotation()
  return self.RoleManager:GetCameraLocationRotation_CPP()
end
function s_CSM_RoleManager_CharacterOperator:GetCharacterLocation()
  if not self.bCharacterTransformValid then
    self:UpdateCachedCharacterTransform()
  end
  return self.CachedCharacterLocation.x, self.CachedCharacterLocation.y, self.CachedCharacterLocation.z
end
function s_CSM_RoleManager_CharacterOperator:GetCharacterRotation()
  if not self.bCharacterTransformValid then
    self:UpdateCachedCharacterTransform()
  end
  return self.CachedCharacterRotation.pitch, self.CachedCharacterRotation.yaw, self.CachedCharacterRotation.roll
end
function s_CSM_RoleManager_CharacterOperator:GetCharacterDirection()
  if not self.bCharacterTransformValid then
    self:UpdateCachedCharacterTransform()
  end
  return self.CachedCharacterDirection.x, self.CachedCharacterDirection.y, self.CachedCharacterDirection.z
end
function s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterLocation()
  return self.RoleManager:GetCurrentCharacterLocation_CPP()
end
function s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterFeetLocation()
  return self.RoleManager:GetCurrentCharacterFeetLocation_CPP()
end
function s_CSM_RoleManager_CharacterOperator:GetCurrentCharacterID()
  return self.RoleManager:Ca_GetCurrentCharacterID()
end
function s_CSM_RoleManager_CharacterOperator:NotifyStartAssembleCharactersFromLua(teleportTransform, desiredSlotIndex, bSilenceSwitch)
  local silenceVal = bSilenceSwitch == nil and true or bSilenceSwitch
  _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:NotifyStartAssembleCharactersFromLua called. Current WorldState: %s, HasTeleport: %s, DesiredSlotIndex: %s, bSilenceSwitch: %s", tostring(_SP.WorldStateSystem:GetCurrentWorldState()), tostring(teleportTransform ~= nil), tostring(desiredSlotIndex), tostring(silenceVal))
  self:_RefreshCharacterAssembleSkinID()
  local _v0 = self.RoleManager
  _v0:NotifyStartAssembleCharactersFromLua(teleportTransform or UE.FTransform.Identity, desiredSlotIndex or -1, silenceVal)
end
function s_CSM_RoleManager_CharacterOperator:ForceStartAssembleCharactersFromLua(teleportTransform, desiredSlotIndex, bSilenceSwitch)
  local silenceVal = bSilenceSwitch == nil and true or bSilenceSwitch
  _SP.Logger.LogFormat("s_CSM_RoleManager_CharacterOperator:ForceStartAssembleCharactersFromLua called. HasTeleport: %s, DesiredSlotIndex: %s, bSilenceSwitch: %s", tostring(teleportTransform ~= nil), tostring(desiredSlotIndex), tostring(silenceVal))
  if self.RoleManager == nil then
    _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:ForceStartAssembleCharactersFromLua RoleManager is nil")
    return
  end
  self:_RefreshCharacterAssembleSkinID()
  local _v0 = self.RoleManager
  _v0:NotifyStartAssembleCharactersFromLua(teleportTransform or UE.FTransform.Identity, desiredSlotIndex or -1, silenceVal)
end
function s_CSM_RoleManager_CharacterOperator:CallRegisteredPlayerBuffEffectList(buff_effect_id_list)
  local BuffEffectIDs = UE.TArray(0)
  for _k0, buff_effect_id in ipairs(buff_effect_id_list) do
    BuffEffectIDs:Add(buff_effect_id)
  end
  local FSP_PlayerBuffEffectInitData = UE.FSP_PlayerBuffEffectInitData()
  FSP_PlayerBuffEffectInitData.BuffEffectIDs = BuffEffectIDs
  self.RoleManager:CallRegisteredPlayerBuffEffectList(FSP_PlayerBuffEffectInitData)
end
function s_CSM_RoleManager_CharacterOperator:CallUnRegisteredPlayerBuffEffectList(buff_effect_id_list)
  local BuffEffectIDs = UE.TArray(0)
  for _k0, buff_effect_id in ipairs(buff_effect_id_list) do
    BuffEffectIDs:Add(buff_effect_id)
  end
  local FSP_PlayerBuffEffectInitData = UE.FSP_PlayerBuffEffectInitData()
  FSP_PlayerBuffEffectInitData.BuffEffectIDs = BuffEffectIDs
  self.RoleManager:CallUnRegisteredPlayerBuffEffectList(FSP_PlayerBuffEffectInitData)
end
function s_CSM_RoleManager_CharacterOperator:GetSocketLocationAndOffset()
  return self.RoleManager:GetSocketLocationAndOffset_CPP()
end
function s_CSM_RoleManager_CharacterOperator:DisableCharacterSpecialAction(Enable)
  if self.RoleManager ~= nil then
    self.RoleManager:DisableCharacterSpecialAction(Enable)
  end
end
function s_CSM_RoleManager_CharacterOperator:_RefreshCharacterAssembleSkinID()
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:_RefreshCharacterAssembleSkinID: RoleManager is nil")
    return
  end
  local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PlayerDetailDataModule == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:_RefreshCharacterAssembleSkinID: PlayerDetailData module not found !")
    return
  end
  local inst_id_list = PlayerDetailDataModule:GetCurrentTeamCharacterInstIDsConst()
  if inst_id_list == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:_RefreshCharacterAssembleSkinID: Current team character inst id list not found !")
    return
  end
  for _k0, inst_id in pairs(inst_id_list) do
    local character_data = PlayerDetailDataModule:GetCharacterData(inst_id)
    if character_data == nil then
      _SP.Logger.LogWarn("s_CSM_RoleManager_CharacterOperator:_RefreshCharacterAssembleSkinID: Character data not found by inst_id = %s", tostring(inst_id))
    else
      self.RoleManager:SetAssembleSkinID(character_data.pawn_id, PlayerDetailDataModule:GetCharacterPawnSkinID(character_data.skin_id))
    end
  end
  self:RefreshEnterExitBattleEffect()
end
function s_CSM_RoleManager_CharacterOperator:SetCharacterAssembleSkinID(PawnID, SkinID)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:SetCharacterAssembleSkinID: RoleManager is nil")
    return
  end
  _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:SetCharacterAssembleSkinID: PawnID=%s, SkinID=%s", tostring(PawnID), tostring(SkinID))
  self.RoleManager:SetAssembleSkinID(PawnID, SkinID)
end
function s_CSM_RoleManager_CharacterOperator:ApplyCharacterSkin(PawnID, SkinIdx)
  local ret = false
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:ApplyCharacterSkin: RoleManager is nil")
  else
    _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:ApplyCharacterSkin: PawnID=%s, SkinID=%s", tostring(PawnID), tostring(SkinIdx))
    ret = self.RoleManager:ApplyHeroSkin(PawnID, SkinIdx)
  end
  return ret
end
function s_CSM_RoleManager_CharacterOperator:GetCharacterDefaultSkin(PawnID)
  local ret = -1
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:GetCharacterDefaultSkin: RoleManager is nil")
  else
    _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:GetCharacterDefaultSkin: PawnID=%s", tostring(PawnID))
    ret = self.RoleManager:GetHeroDefaultSkinID(PawnID)
  end
  return ret
end
function s_CSM_RoleManager_CharacterOperator:ApplyCharacterSkinWithHandle(PawnID, SkinID)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:ApplyCharacterSkinWithHandle: RoleManager is nil")
    return nil
  end
  _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:ApplyCharacterSkinWithHandle: PawnID=%s, SkinID=%s", tostring(PawnID), tostring(SkinID))
  return self.RoleManager:ApplyCharacterSkinWithHandle(PawnID, SkinID)
end
function s_CSM_RoleManager_CharacterOperator:ResetCharacterSkin(PawnID)
  local ret = false
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:ResetCharacterSkin: RoleManager is nil")
  else
    _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:ResetCharacterSkin: PawnID=%s", tostring(PawnID))
    ret = self.RoleManager:ResetToDefaultSkin(PawnID)
  end
  return ret
end
function s_CSM_RoleManager_CharacterOperator:ResetToDefaultSkinWithHandle(PawnID)
  if self.RoleManager == nil then
    _SP.Logger.LogError("s_CSM_RoleManager_CharacterOperator:ResetToDefaultSkinWithHandle: RoleManager is nil")
    return nil
  end
  _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:ResetToDefaultSkinWithHandle: PawnID=%s", tostring(PawnID))
  return self.RoleManager:ResetToDefaultSkinWithHandle(PawnID)
end
function s_CSM_RoleManager_CharacterOperator:SetActiveSkinIndex(PawnID, SkinIdx)
  if self.RoleManager ~= nil then
    if self.RoleManager.SetAssembleSkinIndex ~= nil then
      self.RoleManager:SetAssembleSkinIndex(PawnID, SkinIdx)
    end
  end
end
function s_CSM_RoleManager_CharacterOperator:TestGemData(FSP_OutsideBattleData)
  self.RoleManager:InitPlayerOutsideBattleData(FSP_OutsideBattleData)
end
function s_CSM_RoleManager_CharacterOperator:SetSpecialMoveEnable(SpecialMoveType, bEnable, Source)
  _SP.Logger.LogWithGFrameNumber("s_CSM_RoleManager_CharacterOperator:SetSpecialMoveEnable SpecialMoveType : %d, bEnable : %s, Source : %s", SpecialMoveType, bEnable, Source)
  if bEnable then
    local disableSourceList = self.SpecialMoveDisableMap[SpecialMoveType]
    if disableSourceList then
      disableSourceList[Source] = nil
      if 0 < _SP.SPUtil.CountTableNum(disableSourceList) then
        return
      end
      self.RoleManager:SetSpecialMoveEnable(SpecialMoveType, bEnable)
      return
    end
    self.RoleManager:SetSpecialMoveEnable(SpecialMoveType, bEnable)
    return
  end
  if not self.SpecialMoveDisableMap[SpecialMoveType] then
    self.SpecialMoveDisableMap[SpecialMoveType] = {}
  end
  local disableSourceList_2 = self.SpecialMoveDisableMap[SpecialMoveType]
  disableSourceList_2[Source] = true
  self.RoleManager:SetSpecialMoveEnable(SpecialMoveType, bEnable)
end
function s_CSM_RoleManager_CharacterOperator:CheckCurrentGemDataMode()
  if _SP.ModuleManager.CurrentModuleType == _SP.CommonDefine.ModuleType.WantedPoster then
    local WantedPosterGameplay = self:GetOtherSubModule("WantedPosterGameplay")
    if WantedPosterGameplay then
      if WantedPosterGameplay:GetWantedMode() == _SP.DataManager.DataEnumTypeConfig.WantedModeType.HilbertHotel then
        return true
      end
      return false
    end
    return false
  end
  return false
end
function s_CSM_RoleManager_CharacterOperator:GetCharacterGemData(inst_id)
  local FSP_OutsideBattleData = UE.FSP_OutsideBattleData()
  FSP_OutsideBattleData.InstID = inst_id
  local PDDModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if PDDModule then
    local character_data = PDDModule:GetCharacterData(inst_id)
    if character_data == nil then
      return nil
    end
    local WPGemSystem = self:GetOtherSubModule("WantedPosterGemSystem")
    if WPGemSystem then
      local levelParamData = WPGemSystem:GetCurCharacterGemParams(inst_id)
      if _SP.SPUtil.CountTableNum(levelParamData) <= 0 then
        return FSP_OutsideBattleData
      end
      for ID, GemParamList in pairs(levelParamData) do
        for _k2, gemData in pairs(GemParamList) do
          for _k1, gemParam in pairs(gemData) do
            local FSP_GemLevelParam = UE.FSP_GemLevelParam()
            FSP_GemLevelParam.ID = ID
            FSP_GemLevelParam.GemID = gemParam.GemID or 0
            FSP_GemLevelParam.Index = gemParam.Index or 0
            FSP_GemLevelParam.GemLevel = gemParam.GemLevel or 0
            if gemParam.ParamList then
              if type(gemParam.ParamList) == "table" then
                for _k0, paramValue in ipairs(gemParam.ParamList) do
                  local num = tonumber(paramValue)
                  if num then
                    FSP_GemLevelParam.ParamList:Add(num)
                  end
                end
              end
            end
            FSP_OutsideBattleData.GemLevelParamList:Add(FSP_GemLevelParam)
          end
        end
      end
      return FSP_OutsideBattleData
    end
    return FSP_OutsideBattleData
  end
  return nil
end
function s_CSM_RoleManager_CharacterOperator:GetTeamGemData()
  if self:CheckCurrentGemDataMode() then
    local PlayerDetailDataModule = self:GetOtherSubModule("PlayerDetailDataModule")
    if PlayerDetailDataModule ~= nil then
      local team_inst_id_list = PlayerDetailDataModule:GetCurrentTeamInstIDList()
      if team_inst_id_list ~= nil then
        for _k0, inst_id in pairs(team_inst_id_list) do
          if inst_id ~= 0 then
            local FSP_OutsideBattleData = self:GetCharacterGemData(inst_id)
            if FSP_OutsideBattleData ~= nil then
              self.RoleManager:InitPlayerOutsideBattleData(FSP_OutsideBattleData)
            end
          end
        end
      end
    end
    return
  end
end
return s_CSM_RoleManager_CharacterOperator