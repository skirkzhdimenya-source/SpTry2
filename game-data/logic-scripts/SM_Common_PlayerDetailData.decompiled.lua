local SM_Common_PlayerDetailData = _SP.MakeClass(_SP.CommonDefine.LuaFilePath.SubModuleBase)
SM_Common_PlayerDetailData.SubModuleConfig = _SP.MakeClass("Module/CommonSubModule/SubModule_PlayerDetailData/SMC_Common_PlayerDetailData"):New()
SM_Common_PlayerDetailData.SystemListConfig = _SP.MakeClass("Module/CommonSubModule/SubModule_PlayerDetailData/SL_Common_PlayerDetailData"):New()
function SM_Common_PlayerDetailData:OnConstruct(MainModuleConfig)
  self.CharacterDataClass = require("Module/CommonSubModule/SubModule_PlayerDetailData/ModuleSystem/Utils/CharacterData")
  self.CharacterDataSource = _SP.DataManager.DataEnumTypeConfig.CharacterDataSource
  self.CharacterOutsideAttribute = self:GetSubModuleSystem("CharacterOutsideAttribute")
  self.CharacterDataSystem = self:GetSubModuleSystem("CharacterData")
  self.CharacterPreviewDataSystem = self:GetSubModuleSystem("CharacterPreviewData")
  self.CharacterTempDataSystem = self:GetSubModuleSystem("CharacterTempData")
  self.OverrideDataSystem = self:GetSubModuleSystem("OverrideData")
  self.EquipmentDataSystem = self:GetSubModuleSystem("EquipmentData")
  self.GuideBookData = self:GetSubModuleSystem("GuideBookData")
  self.OutsideAttribute = self:GetOtherSubModule("OutsideAttribute")
  self.TeamDataSystem = self:GetOtherSubModule("TeamData")
  self.AutoFightTeam = self:GetSubModuleSystem("AutoFightTeam")
end
function SM_Common_PlayerDetailData:OnInitialize(MainModuleConfig)
  _SP.Logger.Log("============>SM_Common_PlayerDetailData:OnInitialize")
  self.ItemTableReader = self:GetOtherSubModule("ItemTableReader")
  self.RedDotUI = self:GetOtherSubModule("RedDotUI")
  local netMode = _SP.NetWork:IsNetMode()
  if not netMode then
    local TeamData = self:GetSubModuleSystem("TeamData")
    local OverrideCharacterIDs = MainModuleConfig.OverrideDefaultCharacterIDList
    if type(OverrideCharacterIDs) == "table" then
      if 0 < #OverrideCharacterIDs then
        TeamData:Debug_SetLocalTeamCharacterIDList(OverrideCharacterIDs)
        _SP.Logger.Log("SM_Common_PlayerDetailData:OverrideDefaultCharacterIDList: " .. table.concat(OverrideCharacterIDs, ","))
      elseif MainModuleConfig.OverrideDefaultCharacterNum ~= nil then
        TeamData:Debug_SetLocalTeamCharacterNum(MainModuleConfig.OverrideDefaultCharacterNum)
        _SP.Logger.Log("SM_Common_PlayerDetailData:OverrideDefaultCharacterNum: " .. MainModuleConfig.OverrideDefaultCharacterNum)
      end
    elseif MainModuleConfig.OverrideDefaultCharacterNum ~= nil then
      TeamData:Debug_SetLocalTeamCharacterNum(MainModuleConfig.OverrideDefaultCharacterNum)
      _SP.Logger.Log("SM_Common_PlayerDetailData:OverrideDefaultCharacterNum: " .. MainModuleConfig.OverrideDefaultCharacterNum)
    end
  end
  _SP.AudioUtil.LoadAudioEventAssetAsyncByTab(self.SubModuleConfig.AudioIDs, "PlayerDetailDataModule")
end
function SM_Common_PlayerDetailData:OnSubModuleActive(WaitingList)
  self:TryPlayLoginEnterBigWorldConversionAudio()
end
function SM_Common_PlayerDetailData:TryPlayLoginEnterBigWorldConversionAudio()
  if _SP.ModuleManager.CurrentModuleType == _SP.CommonDefine.ModuleType.BigWorld then
    local CurrentSwitcher = _SP.SceneManager and _SP.SceneManager.CurrentSwitcher
    local LoadingInfo = CurrentSwitcher and CurrentSwitcher.LoadingInfo
    local FromModule = LoadingInfo and LoadingInfo.FromModule
    if FromModule == _SP.CommonDefine.ModuleType.LoginV1 then
      local CharacterID = 0
      local CurrentCharacterData = self:GetCurrentCharacterData()
      if CurrentCharacterData ~= nil then
        CharacterID = CurrentCharacterData.character_id or 0
      end
      _SP.Logger.Log(string.format("SM_Common_PlayerDetailData:TryPlayLoginEnterBigWorldConversionAudio, CharacterID=%s EventID=%s FromModule=%s", tostring(CharacterID), tostring(self.SubModuleConfig.EnterBigWorldAudio), tostring(FromModule)))
      _SP.AudioUtil.PlayConversionAudioAt2DAsync(CharacterID, self.SubModuleConfig.EnterBigWorldAudio)
      return
    end
    return
  end
end
function SM_Common_PlayerDetailData:OnUnInitialize()
  _SP.AudioUtil.ReleaseAudioEventAssetByTab(self.SubModuleConfig.AudioIDs)
end
function SM_Common_PlayerDetailData:NeedAutoTickSystem()
  return true
end
function SM_Common_PlayerDetailData:GetCharacterPublicConfig(character_id, try)
  return self.CharacterDataSystem:GetCharacterPublicConfig(character_id, try)
end
function SM_Common_PlayerDetailData:GetCharacterClientConfig(character_id, try)
  return self.CharacterDataSystem:GetCharacterClientConfig(character_id, try)
end
function SM_Common_PlayerDetailData:GetCharacterBodySize(character_id, try)
  return self.CharacterDataSystem:GetCharacterBodySize(character_id, try)
end
function SM_Common_PlayerDetailData:GetBodySizeHeight(body_size, try)
  return self.CharacterDataSystem:GetBodySizeHeight(body_size, try)
end
function SM_Common_PlayerDetailData:GetCharacterHeight(character_id, try)
  return self.CharacterDataSystem:GetCharacterHeight(character_id, try)
end
function SM_Common_PlayerDetailData:GetCharacterUnlockGainItems(item_id, out_item_id_list)
  return self.CharacterDataSystem:GetCharacterUnlockGainItems(item_id, out_item_id_list)
end
function SM_Common_PlayerDetailData:GuessCharacterDataSource(id)
  if self.CharacterDataSystem:HasCharacter(id) then
    return self.CharacterDataSource.Server
  end
  if self.CharacterTempDataSystem:HasCharacterData(id) then
    return self.CharacterDataSource.Trial
  end
  if self.AutoFightTeam then
    if self.AutoFightTeam:HasCharacterByInstID(id) then
      return self.CharacterDataSource.AutoFight
    end
    if self.CharacterDataClass.IsValidCharacterID(id) then
      return self.CharacterDataSource.Preview
    end
    return nil
  end
  if self.CharacterDataClass.IsValidCharacterID(id) then
    return self.CharacterDataSource.Preview
  end
  return nil
end
function SM_Common_PlayerDetailData:GetCharacterData(inst_id, data_source, try, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  if aggregate_data == nil then
    if data_source == self.CharacterDataSource.Override then
      data_source = self.CharacterDataSource.Server
    end
    local character_data, character_data_2
    if data_source == nil then
      data_source = self:GuessCharacterDataSource(inst_id)
      if data_source == nil then
        return nil
      end
      character_data = nil
      if data_source == self.CharacterDataSource.Server then
        character_data_2 = self.CharacterDataSystem:GetCharacterBaseInfo(inst_id)
        if character_data_2 == nil then
          if not try then
            _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
          end
        end
        return character_data_2
      end
      if data_source == self.CharacterDataSource.Preview then
        character_data_2 = self.CharacterPreviewDataSystem:GetCharacterData(inst_id)
        if character_data_2 == nil then
          if not try then
            _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
          end
        end
        return character_data_2
      end
      if data_source == self.CharacterDataSource.Trial then
        character_data_2 = self.CharacterTempDataSystem:GetCharacterData(inst_id)
        if character_data_2 == nil then
          if not try then
            _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
          end
        end
        return character_data_2
      end
      if data_source == self.CharacterDataSource.AutoFight then
        if self.AutoFightTeam then
          character_data_2 = self.AutoFightTeam:GetCharacterData(inst_id)
          if character_data_2 == nil then
            if not try then
              _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
            end
          end
          return character_data_2
        end
        if not try then
          _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: Unsupported character data source = %s !", tostring(data_source))
        end
        return nil
      end
      if not try then
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: Unsupported character data source = %s !", tostring(data_source))
      end
      return nil
    end
    character_data = nil
    if data_source == self.CharacterDataSource.Server then
      character_data_2 = self.CharacterDataSystem:GetCharacterBaseInfo(inst_id)
      if character_data_2 == nil then
        if not try then
          _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
        end
      end
      return character_data_2
    end
    if data_source == self.CharacterDataSource.Preview then
      character_data_2 = self.CharacterPreviewDataSystem:GetCharacterData(inst_id)
      if character_data_2 == nil then
        if not try then
          _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
        end
      end
      return character_data_2
    end
    if data_source == self.CharacterDataSource.Trial then
      character_data_2 = self.CharacterTempDataSystem:GetCharacterData(inst_id)
      if character_data_2 == nil then
        if not try then
          _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
        end
      end
      return character_data_2
    end
    if data_source == self.CharacterDataSource.AutoFight then
      if self.AutoFightTeam then
        character_data_2 = self.AutoFightTeam:GetCharacterData(inst_id)
        if character_data_2 == nil then
          if not try then
            _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: CharacterData not found by inst_id = %s and data_source = %s", tostring(inst_id), tostring(data_source))
          end
        end
        return character_data_2
      end
      if not try then
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: Unsupported character data source = %s !", tostring(data_source))
      end
      return nil
    end
    if not try then
      _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterData: Unsupported character data source = %s !", tostring(data_source))
    end
    return nil
  end
  return aggregate_data.character_data
end
function SM_Common_PlayerDetailData:GetCharacterDataByTID(character_id, data_source, try, override_source)
  local has_valid_override_source
  if self.OverrideDataSystem == nil then
    has_valid_override_source = false
  else
    has_valid_override_source = self.OverrideDataSystem:IsValidCharacterOverrideSource(override_source)
  end
  local formal_character_data, aggregate_data
  if data_source == nil then
    formal_character_data = self.CharacterDataSystem:GetCharacterDataByTID(character_id, true)
    aggregate_data = formal_character_data ~= nil and self:ResolveCharacterOverrideData(formal_character_data.inst_id, data_source, override_source) or nil
    if aggregate_data == nil then
      if data_source == nil then
        data_source = self.CharacterDataSource.Server
      elseif data_source == self.CharacterDataSource.Override then
        data_source = self.CharacterDataSource.Server
      end
      if data_source == self.CharacterDataSource.Server then
        return self.CharacterDataSystem:GetCharacterDataByTID(character_id, try)
      end
      if data_source == self.CharacterDataSource.Preview then
        return self.CharacterPreviewDataSystem:GetCharacterData(character_id)
      end
      if data_source == self.CharacterDataSource.Trial then
        return self.CharacterTempDataSystem:GetCharacterDataByTID(character_id, try)
      end
      if data_source == self.CharacterDataSource.AutoFight then
        if self.AutoFightTeam then
          return self.AutoFightTeam:GetCharacterDataByTID(character_id, try)
        end
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
        return nil
      end
      _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
      return nil
    end
    return aggregate_data.character_data
  end
  if data_source == self.CharacterDataSource.Override then
    formal_character_data = self.CharacterDataSystem:GetCharacterDataByTID(character_id, true)
    aggregate_data = formal_character_data ~= nil and self:ResolveCharacterOverrideData(formal_character_data.inst_id, data_source, override_source) or nil
    if aggregate_data == nil then
      if data_source == nil then
        data_source = self.CharacterDataSource.Server
      elseif data_source == self.CharacterDataSource.Override then
        data_source = self.CharacterDataSource.Server
      end
      if data_source == self.CharacterDataSource.Server then
        return self.CharacterDataSystem:GetCharacterDataByTID(character_id, try)
      end
      if data_source == self.CharacterDataSource.Preview then
        return self.CharacterPreviewDataSystem:GetCharacterData(character_id)
      end
      if data_source == self.CharacterDataSource.Trial then
        return self.CharacterTempDataSystem:GetCharacterDataByTID(character_id, try)
      end
      if data_source == self.CharacterDataSource.AutoFight then
        if self.AutoFightTeam then
          return self.AutoFightTeam:GetCharacterDataByTID(character_id, try)
        end
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
        return nil
      end
      _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
      return nil
    end
    return aggregate_data.character_data
  end
  if has_valid_override_source then
    formal_character_data = self.CharacterDataSystem:GetCharacterDataByTID(character_id, true)
    aggregate_data = formal_character_data ~= nil and self:ResolveCharacterOverrideData(formal_character_data.inst_id, data_source, override_source) or nil
    if aggregate_data == nil then
      if data_source == nil then
        data_source = self.CharacterDataSource.Server
      elseif data_source == self.CharacterDataSource.Override then
        data_source = self.CharacterDataSource.Server
      end
      if data_source == self.CharacterDataSource.Server then
        return self.CharacterDataSystem:GetCharacterDataByTID(character_id, try)
      end
      if data_source == self.CharacterDataSource.Preview then
        return self.CharacterPreviewDataSystem:GetCharacterData(character_id)
      end
      if data_source == self.CharacterDataSource.Trial then
        return self.CharacterTempDataSystem:GetCharacterDataByTID(character_id, try)
      end
      if data_source == self.CharacterDataSource.AutoFight then
        if self.AutoFightTeam then
          return self.AutoFightTeam:GetCharacterDataByTID(character_id, try)
        end
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
        return nil
      end
      _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
      return nil
    end
    return aggregate_data.character_data
  end
  if data_source == self.CharacterDataSource.Server then
    return self.CharacterDataSystem:GetCharacterDataByTID(character_id, try)
  end
  if data_source == self.CharacterDataSource.Preview then
    return self.CharacterPreviewDataSystem:GetCharacterData(character_id)
  end
  if data_source == self.CharacterDataSource.Trial then
    return self.CharacterTempDataSystem:GetCharacterDataByTID(character_id, try)
  end
  if data_source == self.CharacterDataSource.AutoFight then
    if self.AutoFightTeam then
      return self.AutoFightTeam:GetCharacterDataByTID(character_id, try)
    end
    _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
    return nil
  end
  _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataByTID: Unsupported character data source = %s !", tostring(data_source))
  return nil
end
function SM_Common_PlayerDetailData:GetCharacterDataMap(data_source, out_character_data_map)
  if data_source == nil then
    return self.CharacterDataSystem:GetCharacterList()
  end
  if data_source == self.CharacterDataSource.Server then
    return self.CharacterDataSystem:GetCharacterList()
  end
  if data_source == self.CharacterDataSource.Override then
    local _v0
    if self.OverrideDataSystem == nil then
      _v0 = out_character_data_map or {}
    else
      _v0 = self.OverrideDataSystem:GetOverrideCharacterDataMap(out_character_data_map) or out_character_data_map or {}
    end
    return _v0
  end
  if data_source == self.CharacterDataSource.Trial then
    return self.CharacterTempDataSystem:GetCharacterDataMap()
  end
  if data_source == self.CharacterDataSource.AutoFight then
    if self.AutoFightTeam then
      return self.AutoFightTeam:GetCharacterDataMap()
    end
    if data_source == self.CharacterDataSource.Preview then
      return nil
    end
    _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataMap: Unsupported character data source = %s !", tostring(data_source))
    return nil
  end
  if data_source == self.CharacterDataSource.Preview then
    return nil
  end
  _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterDataMap: Unsupported character data source = %s !", tostring(data_source))
  return nil
end
function SM_Common_PlayerDetailData:GetCharacterPreviewData(character_id, level)
  return self.CharacterPreviewDataSystem:GetCharacterData(character_id, level)
end
function SM_Common_PlayerDetailData:FindCharacterData(data_source, character_id)
  local character_data_list = {}
  local character_data_map = self:GetCharacterDataMap(data_source)
  if character_data_map == nil then
    return character_data_list
  end
  for _k0, character_data in pairs(character_data_map) do
    if character_data.character_id == character_id then
      character_data_list[#character_data_list + 1] = character_data
    end
  end
  return character_data_list
end
function SM_Common_PlayerDetailData:GetSortedCharacterList(data_source, entry_type, team_index)
  if data_source == nil then
    return self.CharacterDataSystem:GetSortedCharacterList(entry_type, team_index)
  end
  if data_source == self.CharacterDataSource.Server then
    return self.CharacterDataSystem:GetSortedCharacterList(entry_type, team_index)
  end
  if data_source == self.CharacterDataSource.Trial then
    return self.CharacterTempDataSystem:GetSortedCharacterList(entry_type, team_index)
  end
  if data_source == self.CharacterDataSource.AutoFight then
    if self.AutoFightTeam then
      return self.AutoFightTeam:GetSortedCharacterList(entry_type, team_index)
    end
    if data_source == self.CharacterDataSource.Preview then
      return nil
    end
    _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetSortedCharacterList: Unsupported character data source = %s !", tostring(data_source))
    return nil
  end
  if data_source == self.CharacterDataSource.Preview then
    return nil
  end
  _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetSortedCharacterList: Unsupported character data source = %s !", tostring(data_source))
  return nil
end
function SM_Common_PlayerDetailData:GetCurrentCharacterData()
  local RoleManagerModule = _SP.ModuleManager:GetSubModule("RoleManager")
  return RoleManagerModule ~= nil and self:GetCharacterData(RoleManagerModule:GetCurrentCharacterInstID()) or nil
end
function SM_Common_PlayerDetailData:IsCharacterUnlock(inst_id)
  return self.CharacterDataSystem:HasCharacter(inst_id)
end
function SM_Common_PlayerDetailData:IsCharacterUnlockByCharacterID(character_id)
  return self.CharacterDataSystem:GetCharacterDataByTID(character_id, true) ~= nil
end
function SM_Common_PlayerDetailData:GetCharacterUnlockCount()
  return self.CharacterDataSystem:GetCharacterUnlockCount()
end
function SM_Common_PlayerDetailData:IsCharacterCanUse(inst_id)
  return self.CharacterDataSystem:HasCharacter(inst_id) or self.CharacterTempDataSystem:HasCharacterData(inst_id)
end
function SM_Common_PlayerDetailData:IsCharacterCanUseByCharacterID(character_id, data_source)
  return self:GetCharacterDataByTID(character_id, data_source, true) ~= nil
end
function SM_Common_PlayerDetailData:GetMainCharacterID_Male()
  return self.CharacterDataClass.MAIN_CHARACTER_ID_MALE
end
function SM_Common_PlayerDetailData:GetMainCharacterID_Female()
  return self.CharacterDataClass.MAIN_CHARACTER_ID_FEMALE
end
function SM_Common_PlayerDetailData:GetCurrentMainCharacterID()
  local PlayerInfo = _SP.NetWork:GetPlayerInfo()
  return PlayerInfo ~= nil and PlayerInfo.gender == _SP.MsgEnum.EnmGender.ENM_GENDER_MALE and self:GetMainCharacterID_Male() or self:GetMainCharacterID_Female()
end
function SM_Common_PlayerDetailData:GetCurrentFamilyCharacterID()
  local PlayerInfo = _SP.NetWork:GetPlayerInfo()
  return PlayerInfo ~= nil and PlayerInfo.gender == _SP.MsgEnum.EnmGender.ENM_GENDER_MALE and self:GetMainCharacterID_Female() or self:GetMainCharacterID_Male()
end
function SM_Common_PlayerDetailData:IsMainCharacterID(character_id)
  return character_id == self:GetMainCharacterID_Male() and true or character_id == self:GetMainCharacterID_Female()
end
function SM_Common_PlayerDetailData:IsMainCharacterInstID(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  local _v0
  if character_data == nil then
    _v0 = false
  else
    _v0 = character_data.character_id == self:GetCurrentMainCharacterID()
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetCharacterIDByInstID(inst_id, data_source, try)
  local character_data = self:GetCharacterData(inst_id, data_source, try)
  return character_data == nil and 0 or character_data.character_id or 0
end
function SM_Common_PlayerDetailData:GetCharacterIDListByInstIDList(inst_id_list, data_source, try)
  local character_id_list = {}
  for _k0, inst_id in ipairs(inst_id_list) do
    local character_data = self:GetCharacterData(inst_id, data_source)
    if character_data == nil then
      if not try then
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetCharacterIDListByInstIDList: Character data not found by inst id = %s", tostring(inst_id))
      end
    else
      character_id_list[#character_id_list + 1] = character_data.character_id
    end
  end
  return character_id_list
end
function SM_Common_PlayerDetailData:GetInstIDToCharacterIDMap(inst_id_list, data_source, try)
  local inst_id_to_character_id = {}
  for _k0, inst_id in ipairs(inst_id_list) do
    local character_data = self:GetCharacterData(inst_id, data_source)
    if character_data == nil then
      if not try then
        _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetInstIDToCharacterIDMap: Character data not found by inst id = %s", tostring(inst_id))
      end
    else
      inst_id_to_character_id[inst_id] = character_data.character_id
    end
  end
  return inst_id_to_character_id
end
function SM_Common_PlayerDetailData:GetInstIDByCharacterID(character_id, data_source, try)
  if data_source == nil then
    return self.CharacterDataSystem:GetInstIDByCharacterID(character_id, try)
  end
  if data_source == self.CharacterDataSource.Server then
    return self.CharacterDataSystem:GetInstIDByCharacterID(character_id, try)
  end
  if data_source == self.CharacterDataSource.Preview then
    return character_id
  end
  if data_source == self.CharacterDataSource.Trial then
    return self.CharacterTempDataSystem:GetInstIDByCharacterID(character_id, try)
  end
  if data_source == self.CharacterDataSource.AutoFight then
    if self.AutoFightTeam then
      return self.AutoFightTeam:GetInstIDByCharacterID(character_id, try)
    end
    _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetInstIDByCharacterID: Unsupported character data source = %s !", tostring(data_source))
    return 0
  end
  _SP.Logger.LogWarn("SM_Common_PlayerDetailData:GetInstIDByCharacterID: Unsupported character data source = %s !", tostring(data_source))
  return 0
end
function SM_Common_PlayerDetailData:GetCharacterFixedAttributeID(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data == nil and 0 or character_data.Fixed_Attribute_Id or 0
end
function SM_Common_PlayerDetailData:GetCharacterExp(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data ~= nil and character_data.exp or self.CharacterDataClass.MIN_EXP
end
function SM_Common_PlayerDetailData:GetCharacterMaxExp(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data ~= nil and self:GetCharacterMaxExpFromTable(character_data.character_id, character_data.level) or self.CharacterDataClass.MIN_EXP
end
function SM_Common_PlayerDetailData:GetCharacterMaxExpFromTable(character_id, level)
  return self.CharacterDataSystem:GetMaxExpFromTable(character_id, level)
end
function SM_Common_PlayerDetailData:GetCharacterLevel(inst_id, data_source, override_source)
  local character_data = self:GetCharacterData(inst_id, data_source, nil, override_source)
  return character_data ~= nil and character_data.level or self.CharacterDataClass.MIN_LEVEL
end
function SM_Common_PlayerDetailData:GetCharacterMotiveUniqueID(inst_id, data_source, override_source)
  local character_data = self:GetCharacterData(inst_id, data_source, nil, override_source)
  return character_data == nil and 0 or character_data.motive_uniq_id or 0
end
function SM_Common_PlayerDetailData:GetCharacterMaxLevel(inst_id)
  return self.CharacterDataSystem:GetMaxLevel(inst_id) or self.CharacterDataClass.MIN_LEVEL
end
function SM_Common_PlayerDetailData:GetCharacterCurrentMaxLevel(inst_id)
  return self.CharacterDataSystem:GetCurrentMaxLevel(inst_id) or self.CharacterDataClass.MIN_LEVEL
end
function SM_Common_PlayerDetailData:GetCharacterAutoMatchExpItem(inst_id)
  local cost_item_list, spill_exp = self.CharacterDataSystem:GetAutoMatchExpItem(inst_id)
  return cost_item_list, spill_exp
end
function SM_Common_PlayerDetailData:GetCharacterAutoMatchExpItemFromTable(character_id, exp, level, level_max)
  local cost_item_list, spill_exp = self.CharacterDataSystem:GetAutoMatchExpItemFromTable(character_id, exp, level, level_max)
  return cost_item_list, spill_exp
end
function SM_Common_PlayerDetailData:GetCharacterDestLevelByExpItem(inst_id, cost_item_list)
  local total_exp, currency_count, dest_level, dest_exp = self.CharacterDataSystem:GetDestLevelByExpItem(inst_id, cost_item_list)
  return total_exp, currency_count, dest_level, dest_exp
end
function SM_Common_PlayerDetailData:GetCharacterExpItemList()
  return self.CharacterDataSystem:GetExpItemList()
end
function SM_Common_PlayerDetailData:GetCharacterLevelUpMoneyCostFromTable(character_id, from_level, to_level)
  return self.CharacterDataSystem:GetLevelUpMoneyCostFromTable(character_id, from_level, to_level)
end
function SM_Common_PlayerDetailData:Request_CharacterLevelUp(inst_id, cost_item_list, local_resp)
  self.CharacterDataSystem:Request_LevelUp(inst_id, cost_item_list, local_resp)
end
function SM_Common_PlayerDetailData:Request_CharacterBreakUp(inst_id, local_resp)
  self.CharacterDataSystem:Request_BreakUp(inst_id, local_resp)
end
function SM_Common_PlayerDetailData:Request_CharacterBreakRewardClaim(inst_id, break_lv, local_resp)
  _SP.Logger.LogWithGFrameNumber("SM_Common_PlayerDetailData:Request_CharacterBreakRewardClaim: inst_id = %s, break_lv = %s", tostring(inst_id), tostring(break_lv))
  return self.CharacterDataSystem:Request_BreakRewardClaim(inst_id, break_lv, local_resp)
end
function SM_Common_PlayerDetailData:GetCharacterDestLevelByExpItemFromTable(character_id, exp, level, level_max, cost_item_list)
  local total_exp, currency_count, dest_level, dest_exp = self.CharacterDataSystem:GetDestLevelByExpItemFromTable(character_id, exp, level, level_max, cost_item_list)
  return total_exp, currency_count, dest_level, dest_exp
end
function SM_Common_PlayerDetailData:GetCharacterAttributesWhenLevelUp(inst_id, level)
  return self.CharacterDataSystem:GetAttributesWhenLevelUp(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterAttributesIncreaseWhenLevelUp(inst_id, level_to, level_from, changed_only)
  return self.CharacterDataSystem:GetAttributesIncreaseWhenLevelUp(inst_id, level_to, level_from, changed_only)
end
function SM_Common_PlayerDetailData:GetCharacterBreakUpTemplateID(inst_id, data_source)
  return self:GetCharacterBreakUpTemplateIDFromTable(self:GetCharacterIDByInstID(inst_id, data_source))
end
function SM_Common_PlayerDetailData:GetCharacterBreakUpTemplateIDFromTable(character_id)
  return self.CharacterDataSystem:GetBreakUpTemplateIDFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterBreakLevel(inst_id, data_source, override_source)
  local character_data = self:GetCharacterData(inst_id, data_source, nil, override_source)
  return character_data ~= nil and character_data.break_level or self.CharacterDataClass.MIN_BREAK_LEVEL
end
function SM_Common_PlayerDetailData:GetCharacterMinBreakLevel()
  return self.CharacterDataClass.MIN_BREAK_LEVEL
end
function SM_Common_PlayerDetailData:GetCharacterMaxBreakLevel(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data ~= nil and self:GetCharacterMaxBreakLevelFromTable(character_data.character_id) or self.CharacterDataClass.MIN_BREAK_LEVEL
end
function SM_Common_PlayerDetailData:GetCharacterMaxBreakLevelFromTable(character_id)
  return self.CharacterDataSystem:GetMaxBreakLevelFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterBreakNeedWorldLevel(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data ~= nil and self:GetCharacterBreakNeedWorldLevelFromTable(character_data.character_id, character_data.break_level) or math.huge
end
function SM_Common_PlayerDetailData:GetCharacterBreakNeedWorldLevelFromTable(character_id, break_level)
  return self.CharacterDataSystem:GetBreakNeedWorldLevelFromTable(character_id, break_level)
end
function SM_Common_PlayerDetailData:GetCharacterBreakUpCost(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  if character_data == nil then
    return nil, nil
  end
  local cost_items, cost_currency = self:GetCharacterBreakUpCostFromTable(character_data.character_id, character_data.break_level)
  return cost_items, cost_currency
end
function SM_Common_PlayerDetailData:GetCharacterBreakUpCostFromTable(character_id, break_level)
  local cost_items, cost_currency = self.CharacterDataSystem:GetBreakUpCostFromTable(character_id, break_level)
  return cost_items, cost_currency
end
function SM_Common_PlayerDetailData:GetCharacterBreakUpAwardFromTable(character_id, break_level)
  return self.CharacterDataSystem:GetBreakUpAwardFromTable(character_id, break_level)
end
function SM_Common_PlayerDetailData:GetCharacterAttributesIncreaseWhenBreakUp(inst_id, data_source, changed_only)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data ~= nil and self:GetCharacterAttributesIncreaseWhenBreakUpFromTable(character_data.character_id, character_data.level, character_data.break_level, character_data.break_level + 1, changed_only) or nil
end
function SM_Common_PlayerDetailData:GetCharacterAttributesIncreaseWhenBreakUpFromTable(character_id, level, break_level_from, break_level_to, changed_only)
  return self.CharacterDataSystem:GetAttributesIncreaseWhenBreakUpFromTable(character_id, level, break_level_from, break_level_to, changed_only)
end
function SM_Common_PlayerDetailData:IsCharacterNeedBreak(inst_id)
  return self.CharacterDataSystem:IsNeedBreak(inst_id)
end
function SM_Common_PlayerDetailData:IsCharacterReachBreakWorldLevel(inst_id)
  return self.CharacterDataSystem:IsReachBreakWorldLevel(inst_id)
end
function SM_Common_PlayerDetailData:IsCharacterBreakCostEnough(inst_id)
  return self.CharacterDataSystem:IsBreakCostEnough(inst_id)
end
function SM_Common_PlayerDetailData:IsCharacterCanBreak(inst_id)
  return self.CharacterDataSystem:IsCanBreak(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterBreakAudioID(inst_id)
  return self.CharacterDataSystem:GetBreakAudioID(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterBreakAudioIDFromTable(character_id, break_level)
  return self.CharacterDataSystem:GetBreakAudioIDFromTable(character_id, break_level)
end
function SM_Common_PlayerDetailData:IsCharacterBreakRewardClaimed(inst_id, break_lv)
  return self.CharacterDataSystem:IsBreakRewardClaimed(inst_id, break_lv)
end
function SM_Common_PlayerDetailData:GetCharacterCurrentHp(inst_id)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeValue(inst_id, _SP.DataManager.DataEnumTypeConfig.Attr_Enum.HP)
end
function SM_Common_PlayerDetailData:GetCharacterMaxHp(inst_id)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeValue(inst_id, _SP.DataManager.DataEnumTypeConfig.Attr_Enum.MAXHP)
end
function SM_Common_PlayerDetailData:SetCharacterHPPercentage(inst_id, hp_percent)
  self.CharacterDataSystem:SetCharacterHPPercentage(inst_id, hp_percent)
end
function SM_Common_PlayerDetailData:GetCharacterCurrentPermanentLiquid(inst_id)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeValue(inst_id, _SP.DataManager.DataEnumTypeConfig.Attr_Enum.PERMANENT_LIQUID)
end
function SM_Common_PlayerDetailData:GetCharacterMaxPermanentLiquid(inst_id)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeValue(inst_id, _SP.DataManager.DataEnumTypeConfig.Attr_Enum.PERMANENT_LIQUID_MAX)
end
function SM_Common_PlayerDetailData:SetCharacterPermanentLiquidPercentage(inst_id, permanent_liquid_percent)
  self.CharacterDataSystem:SetCharacterPermanentLiquidPercentage(inst_id, permanent_liquid_percent)
end
function SM_Common_PlayerDetailData:SetCharacterHPAndPermanentLiquid(inst_id, hp_percent, permanent_liquid_percent)
  self.CharacterDataSystem:SetCharacterHPPercentage(inst_id, hp_percent)
  self.CharacterDataSystem:SetCharacterPermanentLiquidPercentage(inst_id, permanent_liquid_percent)
end
function SM_Common_PlayerDetailData:IsCharacterNeedHeal(inst_id)
  return self.CharacterDataSystem:IsCharacterNeedHeal(inst_id)
end
function SM_Common_PlayerDetailData:IsAnyCharacterNeedHeal()
  return self.CharacterDataSystem:IsAnyCharacterNeedHeal()
end
function SM_Common_PlayerDetailData:TryHealAllCharacter()
  return self.CharacterDataSystem:TryHealAllCharacter()
end
function SM_Common_PlayerDetailData:GetCharacterMotiveUniqueIDMap()
  return self.CharacterDataSystem:GetCharacterMotiveUniqueIDMap()
end
function SM_Common_PlayerDetailData:Request_CharacterChangeSkin(inst_id, skin_id, track_action_id)
  return self.CharacterDataSystem:Request_ChangeSkin(inst_id, skin_id, track_action_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinConfig(skin_id, try)
  return self.CharacterDataSystem:GetSkinConfig(skin_id, try)
end
function SM_Common_PlayerDetailData:GetCharacterDefaultSkinID(character_id)
  return self.CharacterDataSystem:GetCharacterDefaultSkinID(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterPawnSkinID(skin_id)
  return self.CharacterDataSystem:GetCharacterPawnSkinID(skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterAffinityPlotID(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterAffinityPlotID(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetUnlockedCharacterAffinityPlotID(inst_id)
  return self.CharacterDataSystem:GetUnlockedCharacterAffinityPlotID(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinCharacterID(skin_id)
  return self.CharacterDataSystem:GetSkinCharacterID(skin_id)
end
function SM_Common_PlayerDetailData:GetSkinIDByPawnSkinID(pawn_skin_id)
  return self.CharacterDataSystem:GetSkinIDByPawnSkinID(pawn_skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterIDByPawnSkinID(pawn_skin_id)
  return self.CharacterDataSystem:GetCharacterIDByPawnSkinID(pawn_skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinName(character_id, skin_id)
  return self.CharacterDataSystem:GetSkinName(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinDesc(character_id, skin_id)
  return self.CharacterDataSystem:GetSkinDesc(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinUnlockItemID(skin_id)
  return self.CharacterDataSystem:GetSkinUnlockItemID(skin_id)
end
function SM_Common_PlayerDetailData:GetSkinIDByUnlockItemID(item_id)
  return self.CharacterDataSystem:GetSkinIDByUnlockItemID(item_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinUnlockMoviePath(skin_id)
  return self.CharacterDataSystem:GetSkinUnlockMoviePath(skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinUnlockIllustrationPath(skin_id)
  return self.CharacterDataSystem:GetSkinUnlockIllustrationPath(skin_id)
end
function SM_Common_PlayerDetailData:IsCharacterSkinUnlocked(skin_id)
  return self.CharacterDataSystem:IsSkinUnlocked(skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterCurrentSkinID(inst_id, data_source)
  local character_data = self:GetCharacterData(inst_id, data_source)
  return character_data == nil and 0 or character_data:GetSkinID() or 0
end
function SM_Common_PlayerDetailData:GetCharacterCurrentPawnSkinID(inst_id, data_source)
  return self.CharacterDataSystem:GetCharacterPawnSkinID(self:GetCharacterCurrentSkinID(inst_id, data_source))
end
function SM_Common_PlayerDetailData:GetCharacterSkinIDList(inst_id, unlocked_only, out_skin_id_list)
  return self.CharacterDataSystem:GetCharacterSkinIDList(inst_id, unlocked_only, out_skin_id_list)
end
function SM_Common_PlayerDetailData:GetCharacterSkinIDListFromTable(character_id, unlocked_only, out_skin_id_list)
  return self.CharacterDataSystem:GetCharacterSkinIDListFromTable(character_id, unlocked_only, out_skin_id_list)
end
function SM_Common_PlayerDetailData:GetSwitchCharacterSequenceID(inst_id, training_func)
  return self.CharacterDataSystem:GetSwitchCharacterSequenceID(inst_id, training_func)
end
function SM_Common_PlayerDetailData:GetSwitchCharacterSequenceIDByCharacterID(character_id, training_func, skin_id)
  return self.CharacterDataSystem:GetSwitchCharacterSequenceIDByCharacterID(character_id, training_func, skin_id)
end
function SM_Common_PlayerDetailData:GetSwitchFunctionSequenceID(inst_id, training_func_from, training_func_to)
  return self.CharacterDataSystem:GetSwitchFunctionSequenceID(inst_id, training_func_from, training_func_to)
end
function SM_Common_PlayerDetailData:GetSwitchFunctionSequenceIDByCharacterID(character_id, training_func_from, training_func_to, skin_id)
  return self.CharacterDataSystem:GetSwitchFunctionSequenceIDByCharacterID(character_id, training_func_from, training_func_to, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterFilterMap(entry_type)
  local element_map, identity_map = self.CharacterDataSystem:GetFilterMap(entry_type)
  return element_map, identity_map
end
function SM_Common_PlayerDetailData:SetCharacterFilterMap(entry_type, element_map, identity_map)
  self.CharacterDataSystem:SetFilterMap(entry_type, element_map, identity_map)
end
function SM_Common_PlayerDetailData:HasCharacterFilterMap(entry_type)
  return self.CharacterDataSystem:HasFilterMap(entry_type)
end
function SM_Common_PlayerDetailData:ResetCharacterFilterMap(entry_type)
  self.CharacterDataSystem:ResetFilterMap(entry_type)
end
function SM_Common_PlayerDetailData:MakeCharacterFilter(entry_type, team_index)
  return self.CharacterDataSystem:MakeFilter(entry_type, team_index)
end
function SM_Common_PlayerDetailData:MakeCharacterFilter_TmpTeam(entry_type, team_index, team_type)
  return self.CharacterDataSystem:MakeFilter_TmpTeam(entry_type, team_index, team_type)
end
function SM_Common_PlayerDetailData:MakeCharacterFilter_Affinity(entry_type)
  return self.CharacterDataSystem:MakeFilter_Affinity(entry_type)
end
function SM_Common_PlayerDetailData:GetCharacterSortData(entry_type)
  local type_2, order = self.CharacterDataSystem:GetSortData(entry_type)
  return type_2, order
end
function SM_Common_PlayerDetailData:SetCharacterSortData(entry_type, sort_type, sort_order)
  self.CharacterDataSystem:SetSortData(entry_type, sort_type, sort_order)
end
function SM_Common_PlayerDetailData:MakeCharacterSorter(entry_type, team_index)
  return self.CharacterDataSystem:MakeSorter(entry_type, team_index)
end
function SM_Common_PlayerDetailData:MakeCharacterSorter_TmpTeam(entry_type, team_index, team_type)
  return self.CharacterDataSystem:MakeSorter_TmpTeam(entry_type, team_index, team_type)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterDataChanged(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterOnDataChanged(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterDataChanged(bind_id)
  self.CharacterDataSystem:UnRegisterOnDataChanged(bind_id)
end
function SM_Common_PlayerDetailData:RegisterCharacterLevelDataChangedDelegate(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterCharacterLevelDataChangedDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterCharacterLevelDataChangedDelegate(bind_id)
  self.CharacterDataSystem:UnRegisterCharacterLevelDataChangedDelegate(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterLevelUp(lua_obj, callback, ...)
  return self.CharacterDataSystem:RegisterOnLevelUp(lua_obj, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterLevelUp(bind_id)
  self.CharacterDataSystem:UnRegisterOnLevelUp(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterBreakUp(lua_obj, callback, ...)
  return self.CharacterDataSystem:RegisterOnBreakUp(lua_obj, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterBreakUp(bind_id)
  self.CharacterDataSystem:UnRegisterOnBreakUp(bind_id)
end
function SM_Common_PlayerDetailData:RegisterCharacterBreakRewardClaimDelegate(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterBreakRewardClaimDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterCharacterBreakRewardClaimDelegate(bind_id)
  self.CharacterDataSystem:UnRegisterBreakRewardClaimDelegate(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnNewCharacter(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterOnNewCharacter(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnNewCharacter(bind_id)
  self.CharacterDataSystem:UnRegisterOnNewCharacter(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterHPChange(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterOnHPChange(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterHPChange(bind_id)
  self.CharacterDataSystem:UnRegisterOnHPChange(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterPermanentLiquidChange(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterOnPermanentLiquidChange(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterPermanentLiquidChange(bind_id)
  self.CharacterDataSystem:UnRegisterOnPermanentLiquidChange(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterEquippedMotiveChange(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterOnEquipDataChange(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterEquippedMotiveChange(bind_id)
  self.CharacterDataSystem:UnRegisterOnEquipDataChange(bind_id)
end
function SM_Common_PlayerDetailData:RegisterOnCharacterEquippedMotiveMapChanged(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterOnMotiveUniqueIDMapChanged(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnCharacterEquippedMotiveMapChanged(bind_id)
  self.CharacterDataSystem:UnRegisterOnMotiveUniqueIDMapChanged(bind_id)
end
function SM_Common_PlayerDetailData:RegisterSkinUnlockedDelegate(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterSkinUnlockedDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterSkinUnlockedDelegate(bind_id)
  return self.CharacterDataSystem:UnRegisterSkinUnlockedDelegate(bind_id)
end
function SM_Common_PlayerDetailData:RegisterCharacterSkinChangedDelegate(lua_object, callback, ...)
  return self.CharacterDataSystem:RegisterCharacterSkinChangedDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterCharacterSkinChangedDelegate(bind_id)
  return self.CharacterDataSystem:UnRegisterCharacterSkinChangedDelegate(bind_id)
end
function SM_Common_PlayerDetailData:GetCharacterIDListByDisplayType(display_type, out_character_id_list)
  return self.CharacterDataSystem:GetCharacterIDListByDisplayType(display_type, out_character_id_list)
end
function SM_Common_PlayerDetailData:GetCharacterDisplayType(character_id)
  return self.CharacterDataSystem:GetCharacterDisplayType(character_id)
end
function SM_Common_PlayerDetailData:IsCharacterDisplayable(character_id)
  return self.CharacterDataSystem:IsCharacterDisplayable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterName(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data == nil and "" or self.CharacterDataSystem:GetCharacterNameFromTable(character_data.character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterNameFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterNameFromTable(character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterNameTransIDFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterNameTransIDFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterNameWithJob(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data == nil and "" or self.CharacterDataSystem:GetCharacterNameWithJobFromTable(character_data.character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterNameWithJobFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterNameWithJobFromTable(character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterNameIcon(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data == nil and "" or self.CharacterDataSystem:GetCharacterNameIconFromTable(character_data.character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterNameIconFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterNameIconFromTable(character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterTitle(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data == nil and "" or self.CharacterDataSystem:GetCharacterTitle(character_data.character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterTitleFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterTitleFromTable(character_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterHeadIcon(inst_id)
  return self.CharacterDataSystem:GetCharacterHeadIcon(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterHeadIconFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterHeadIconFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterCardIcon(inst_id)
  return self.CharacterDataSystem:GetCharacterCardIcon(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterCardIconFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterCardIconFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterCardLargeIcon(inst_id)
  return self.CharacterDataSystem:GetCharacterCardLargeIcon(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterCardLargeIconFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterCardLargeIconFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinDisplayIcon(inst_id)
  return self.CharacterDataSystem:GetCharacterSkinDisplayIcon(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterSkinDisplayIconFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterSkinDisplayIconFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterTeamHeadIcon(inst_id)
  return self.CharacterDataSystem:GetCharacterTeamHeadIcon(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterTeamHeadIconFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterTeamHeadIconFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterImg(inst_id)
  return self.CharacterDataSystem:GetCharacterImg(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterImgFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterImgFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterTrialImg(inst_id)
  return self.CharacterDataSystem:GetCharacterTrialImg(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterTrialImgFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterTrialImgFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterPortraitImgPath(inst_id)
  return self.CharacterDataSystem:GetCharacterPortraitImgPath(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterPortraitImgPathFromTable(character_id, skin_id)
  return self.CharacterDataSystem:GetCharacterPortraitImgPathFromTable(character_id, skin_id)
end
function SM_Common_PlayerDetailData:GetCharacterIdentity(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and self.CharacterDataSystem:GetCharacterIdentityFromTable(character_data.character_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterIdentityFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterIdentityFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterElement(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and self.CharacterDataSystem:GetCharacterElementFromTable(character_data.character_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterElementFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterElementFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterRare(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and self.CharacterDataSystem:GetCharacterRareFromTable(character_data.character_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterRareFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterRareFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterQualityFramePath(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and self:GetCharacterQualityFramePathFromTable(character_data.character_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterQualityFramePathFromTable(character_id)
  return self.SubModuleConfig.CharacterRareQualityFramePath[tonumber(self:GetCharacterRareFromTable(character_id)) or 0]
end
function SM_Common_PlayerDetailData:GetCharacterBattlePosition(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and self.CharacterDataSystem:GetCharacterBattlePositionFromTable(character_data.character_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterBattlePositionFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterBattlePositionFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterCardIllustration(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and self.CharacterDataSystem:GetCharacterCardIllustration(inst_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterCardIllustrationFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterCardIllustrationFromTable(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterAcquireMoviePath(inst_id)
  return self.CharacterDataSystem:GetCharacterAcquireMoviePath(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterAcquireMoviePathFromTable(character_id)
  return self.CharacterDataSystem:GetCharacterAcquireMoviePathFromTable(character_id)
end
function SM_Common_PlayerDetailData:IsTempCharacter(inst_id)
  return self.CharacterTempDataSystem:HasCharacterData(inst_id)
end
function SM_Common_PlayerDetailData:GetTempCharacterTag(inst_id)
  local character_data = self.CharacterTempDataSystem:GetCharacterData(inst_id)
  return character_data ~= nil and character_data:GetTempDataTag() or nil
end
function SM_Common_PlayerDetailData:GetTempCharacterIcon(inst_id)
  local character_data = self.CharacterTempDataSystem:GetCharacterData(inst_id)
  return character_data ~= nil and character_data:GetTempDataIcon() or nil
end
function SM_Common_PlayerDetailData:GetCharacterCornerTagIconPath(inst_id)
  local character_data = self:GetCharacterData(inst_id)
  return character_data ~= nil and character_data:GetCornerTagIconPath() or nil
end
function SM_Common_PlayerDetailData:CollectTempCharacterAffixIDList(inst_id, out_affix_id_list)
  return self.CharacterTempDataSystem:CollectTempCharacterAffixIDList(inst_id, out_affix_id_list)
end
function SM_Common_PlayerDetailData:GetAttributeSourceEnum(name)
  return self.CharacterOutsideAttribute:GetAttributeSourceEnum(name)
end
function SM_Common_PlayerDetailData:GetAttributeSourceName(attr_source)
  return self.CharacterOutsideAttribute:GetAttributeSourceName(attr_source)
end
function SM_Common_PlayerDetailData:GetAttributeEnum(name)
  return self.CharacterOutsideAttribute:GetAttributeEnum(name)
end
function SM_Common_PlayerDetailData:GetAttributeName(attr_enum)
  return self.CharacterOutsideAttribute:GetAttributeName(attr_enum)
end
function SM_Common_PlayerDetailData:GetCharacterOutsideAttributeDataMap(inst_id, data_source)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeDataMap(inst_id, data_source)
end
function SM_Common_PlayerDetailData:GetCharacterOutsideAttributeValueMap(inst_id, data_source)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeValueMap(inst_id, data_source)
end
function SM_Common_PlayerDetailData:GetCharacterOutsideAttributeData(inst_id, attr_enum, data_source)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeData(inst_id, attr_enum, data_source)
end
function SM_Common_PlayerDetailData:GetCharacterOutsideAttributeValue(inst_id, attr_enum, data_source)
  return self.CharacterOutsideAttribute:GetCharacterOutsideAttributeValue(inst_id, attr_enum, data_source)
end
function SM_Common_PlayerDetailData:GetCharacterAttributes(inst_id_list, data_source)
  return self.CharacterOutsideAttribute:GetCharacterAttributes(inst_id_list, data_source)
end
function SM_Common_PlayerDetailData:RegisterCharacterAttributeChangedDelegate(lua_object, callback, ...)
  return self.CharacterOutsideAttribute:RegisterCharacterAttributeChangedDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterCharacterAttributeChangedDelegate(bind_id)
  self.CharacterOutsideAttribute:UnRegisterCharacterAttributeChangedDelegate(bind_id)
end
function SM_Common_PlayerDetailData:GetCharacterShowAttributes(inst_id, data_source)
  return self.CharacterOutsideAttribute:GetCharacterShowAttributes(inst_id, data_source)
end
function SM_Common_PlayerDetailData:BuildCharacterAttributeDisplayDataFullList(attribute_data_map, no_sort)
  return self.CharacterOutsideAttribute:BuildAttributeDisplayDataFullList(attribute_data_map, _SP.DataManager.DataEnumTypeConfig.OutsideAttributeDisplayEntry.CharacterTotal, no_sort)
end
function SM_Common_PlayerDetailData:GetCharacterAttributesAtLevel(character_id, level)
  return self.CharacterPreviewDataSystem:GetCharacterAttributes(character_id, level)
end
function SM_Common_PlayerDetailData:GetCharacterShowAttributesAtLevel(character_id, level)
  return self.CharacterPreviewDataSystem:GetCharacterShowAttributesAtLevel(character_id, level)
end
function SM_Common_PlayerDetailData:TrackDataReport_Bag_BagLimitIntercept(Params)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData then
    BagData:TrackDataReport_Bag_BagLimitIntercept(Params)
    return
  end
end
function SM_Common_PlayerDetailData:GetItemCount(item_id)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and 0 or BagData:GetItemNumByID(item_id) or 0
end
function SM_Common_PlayerDetailData:GetItemDataByID(itemID, bindID)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:GetItemDataByID(itemID, bindID) or nil
end
function SM_Common_PlayerDetailData:GetTimedItemGroup(itemID, expireTime)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:GetTimedItemGroup(itemID, expireTime) or nil
end
function SM_Common_PlayerDetailData:IsTimedItem(itemData)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:IsTimedItem(itemData) or false
end
function SM_Common_PlayerDetailData:GetItemRemainingTime(itemData)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:GetItemRemainingTime(itemData) or nil
end
function SM_Common_PlayerDetailData:UseTimedItem(itemData, count, params)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:UseTimedItem(itemData, count, params) or false
end
function SM_Common_PlayerDetailData:RegisterOnTimedItemStateChanged(luaObject, callback, ...)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and -1 or BagData:RegisterOnTimedItemStateChanged(luaObject, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnTimedItemStateChanged(registerID)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData then
    BagData:UnRegisterOnTimedItemStateChanged(registerID)
  end
end
function SM_Common_PlayerDetailData:RegisterItemUseFailedEvt(luaObject, callback, ...)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and -1 or BagData:RegisterItemUseFailedEvt(luaObject, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterItemUseFailedEvt(registerID)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData then
    BagData:UnRegisterItemUseFailedEvt(registerID)
  end
end
function SM_Common_PlayerDetailData:RegisterOnBagItemUsed(luaObject, callback, ...)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and -1 or BagData:RegisterOnBagItemUsed(luaObject, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnBagItemUsed(registerID)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData then
    BagData:UnRegisterOnBagItemUsed(registerID)
  end
end
function SM_Common_PlayerDetailData:CheckBagFull(itemNumTable, trackSource)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData == nil then
    return false
  end
  return BagData:CheckBagFull(itemNumTable, trackSource)
end
function SM_Common_PlayerDetailData:GetReviveItemList()
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:GetReviveItemList() or nil
end
function SM_Common_PlayerDetailData:UseItemWithCharacterID(itemData, characterID)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData then
    return BagData:UseItemWithCharacterID(itemData, characterID)
  end
  return false
end
function SM_Common_PlayerDetailData:UseItem(item_id, count)
  if type(item_id) == "number" then
    if type(count) == "number" then
      local BagData = self:GetSubModuleSystem("BagData")
      if BagData == nil then
        return
      end
      local item_data = BagData:GetItemDataByID(item_id)
      if item_data == nil then
        return
      end
      item_data.item_num = count
      BagData:UseOneItem(item_data)
      return
    end
    _SP.Logger.LogWarn("SM_Common_PlayerDetailData:UseItem: invalid count = %s", tostring(count))
    return
  end
  _SP.Logger.LogWarn("SM_Common_PlayerDetailData:UseItem: invalid item_id = %s", tostring(item_id))
end
function SM_Common_PlayerDetailData:UseSelectAwardItem(GiftItemID, Count, SelectedItemIDList)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:UseSelectAwardItem(GiftItemID, Count, SelectedItemIDList) or false
end
function SM_Common_PlayerDetailData:RegisterOnBagItemChanged(lua_object, callback, ...)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and -1 or BagData:RegisterOnBagItemChanged(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnBagItemChanged(bind_id)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData ~= nil then
    BagData:UnRegisterOnBagItemChanged(bind_id)
  end
end
function SM_Common_PlayerDetailData:GetMoneyCount(ConstType, ConstID)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and 0 or BagData:GetMoneyCount(ConstType, ConstID) or 0
end
function SM_Common_PlayerDetailData:GetMoneyCountByType(MoneyType)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and 0 or BagData:GetMoneyCountByType(MoneyType) or 0
end
function SM_Common_PlayerDetailData:GetMotiveBagRemainSlot()
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData == nil and 0 or BagData:GetMotiveBagRemainSlot() or 0
end
function SM_Common_PlayerDetailData:SetFilterRule(FilterType, FilterRule, SubFilterType)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData ~= nil then
    BagData:SetFilterRule(FilterType, FilterRule, SubFilterType)
  end
end
function SM_Common_PlayerDetailData:SetBagEquipFilterContext(FilterContext)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData ~= nil then
    BagData:SetEquipFilterContext(FilterContext)
  end
end
function SM_Common_PlayerDetailData:GetBagEquipFilterContext()
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData == nil then
    return nil
  end
  return BagData:GetEquipFilterContext()
end
function SM_Common_PlayerDetailData:GetItemListByShowType(showTypeList)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData == nil then
    return {}
  end
  return BagData:GetItemListByShowType(showTypeList)
end
function SM_Common_PlayerDetailData:GetFilterRule(FilterType)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData == nil then
    return nil
  end
  return BagData:GetFilterRule(FilterType)
end
function SM_Common_PlayerDetailData:GetSubFilterRule(FilterType)
  local BagData = self:GetSubModuleSystem("BagData")
  if BagData == nil then
    return nil
  end
  return BagData:GetSubFilterRule(FilterType)
end
function SM_Common_PlayerDetailData:IsEquipment(itemID)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:IsEquipment(itemID) or false
end
function SM_Common_PlayerDetailData:GM_GetItemDataByID(itemID)
  local ItemData = self:GetSubModuleSystem("BagData")
  return ItemData ~= nil and ItemData:GM_GetItemDataByID(itemID) or nil
end
function SM_Common_PlayerDetailData:GetEquipItemDataSorterContexByRule(RuleType, SortOrder)
  local BagData = self:GetSubModuleSystem("BagData")
  return BagData ~= nil and BagData:GetEquipItemDataSorterContexByRule(RuleType, SortOrder) or nil
end
function SM_Common_PlayerDetailData:Request_TalentData(local_resp)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData ~= nil then
    TalentData:Request_TalentData(local_resp)
  end
end
function SM_Common_PlayerDetailData:Request_TalentLevelUp(inst_id, node_id, local_resp)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData ~= nil then
    TalentData:Request_TalentLevelUp(inst_id, node_id, local_resp)
  end
end
function SM_Common_PlayerDetailData:GetCharacterTalentTemplateID(inst_id, try)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterTalentTemplateID(inst_id, try) or nil
end
function SM_Common_PlayerDetailData:IsSkillTalentNode(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsSkillNode(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsAttributeTalentNode(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsAttributeNode(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeLevel(inst_id, node_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData, _v0
  if aggregate_data == nil then
    TalentData = self:GetSubModuleSystem("TalentData")
    _v0 = TalentData == nil and 0 or TalentData:GetNodeLevel(inst_id, node_id) or 0
    return _v0
  end
  if aggregate_data.talent_data == nil then
    TalentData = self:GetSubModuleSystem("TalentData")
    _v0 = TalentData == nil and 0 or TalentData:GetNodeLevel(inst_id, node_id) or 0
    return _v0
  end
  local node_data = aggregate_data.talent_data.SkillNodeMap[node_id] or aggregate_data.talent_data.AttributeNodeMap[node_id]
  return node_data == nil and 0 or node_data.Level + node_data.ExtraLevel or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeTotalLevel(inst_id, include_extra_level, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData, _v0
  if aggregate_data == nil then
    TalentData = self:GetSubModuleSystem("TalentData")
    _v0 = TalentData == nil and 0 or TalentData:GetNodeTotalLevel(inst_id, include_extra_level) or 0
    return _v0
  end
  if aggregate_data.talent_data == nil then
    TalentData = self:GetSubModuleSystem("TalentData")
    _v0 = TalentData == nil and 0 or TalentData:GetNodeTotalLevel(inst_id, include_extra_level) or 0
    return _v0
  end
  local total_level = 0
  for _k0, node_data in pairs(aggregate_data.talent_data.SkillNodeMap) do
    total_level = total_level + node_data.Level + (include_extra_level and node_data.ExtraLevel or 0)
  end
  for _k1, node_data_2 in pairs(aggregate_data.talent_data.AttributeNodeMap) do
    total_level = total_level + node_data_2.Level + (include_extra_level and node_data_2.ExtraLevel or 0)
  end
  return total_level
end
function SM_Common_PlayerDetailData:GetTalentNodeLevelDetails(inst_id, node_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData, base_level, extra_level
  if aggregate_data == nil then
    TalentData = self:GetSubModuleSystem("TalentData")
    if TalentData == nil then
      return 0, 0
    end
    base_level, extra_level = TalentData:GetNodeLevelDetails(inst_id, node_id)
    return base_level, extra_level
  end
  if aggregate_data.talent_data == nil then
    TalentData = self:GetSubModuleSystem("TalentData")
    if TalentData == nil then
      return 0, 0
    end
    base_level, extra_level = TalentData:GetNodeLevelDetails(inst_id, node_id)
    return base_level, extra_level
  end
  local node_data = aggregate_data.talent_data.SkillNodeMap[node_id] or aggregate_data.talent_data.AttributeNodeMap[node_id]
  return node_data == nil and 0 or node_data.Level or 0, node_data == nil and 0 or node_data.ExtraLevel or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeMaxLevel(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeMaxLevel(inst_id, node_id) or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeTotalMaxLevel(inst_id, include_extra_level)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeTotalMaxLevel(inst_id, include_extra_level) or 0
end
function SM_Common_PlayerDetailData:IsTalentNodeUnlock(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeUnlock(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsTalentNodeMaxLevel(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeMaxLevel(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeParentList(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeParentList(inst_id, node_id) or nil
end
function SM_Common_PlayerDetailData:IsTalentNodeParentUnlock(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeParentUnlock(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeUnlockLevel(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeUnlockLevel(inst_id, node_id) or math.huge
end
function SM_Common_PlayerDetailData:IsTalentNodeUnlockLevelEnough(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeUnlockLevelEnough(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeUpgradeBreakLevelLimit(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeUpgradeBreakLevelLimit(inst_id, node_id) or 0
end
function SM_Common_PlayerDetailData:IsTalentNodeUpgradeBreakLevelEnough(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeUpgradeBreakLevelEnough(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeUnlockLevelBySkillGroupID(inst_id, skill_group_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeUnlockLevelBySkillGroupID(inst_id, skill_group_id) or math.huge
end
function SM_Common_PlayerDetailData:GetTalentNodeLevelUpCost(inst_id, node_id, level)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData == nil then
    return nil, nil
  end
  local cost_item_list, cost_currency = TalentData:GetNodeLevelUpCost(inst_id, node_id, level)
  return cost_item_list, cost_currency
end
function SM_Common_PlayerDetailData:GetTalentNodeLevelUpCostFromTable(character_id, node_id, from_node_level, to_node_level, max_break_level, out_material_data_list)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData == nil then
    return nil, nil
  end
  local cost_item_list, cost_currency = TalentData:GetNodeLevelUpCostFromTable(character_id, node_id, from_node_level, to_node_level, max_break_level, out_material_data_list)
  return cost_item_list, cost_currency
end
function SM_Common_PlayerDetailData:IsTalentNodeLevelUpCostEnough(inst_id, node_id, level)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeLevelUpCostEnough(inst_id, node_id, level)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillID(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeSkillID(inst_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeIDBySkillID(inst_id, skill_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeIDBySkillID(inst_id, skill_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillType(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeSkillType(inst_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillLevel(inst_id, node_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData_2, skill_level, skill_level_max
  if aggregate_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    if TalentData_2 == nil then
      return nil, nil
    end
    skill_level, skill_level_max = TalentData_2:GetNodeSkillLevel(inst_id, node_id)
    return skill_level, skill_level_max
  end
  if aggregate_data.talent_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    if TalentData_2 == nil then
      return nil, nil
    end
    skill_level, skill_level_max = TalentData_2:GetNodeSkillLevel(inst_id, node_id)
    return skill_level, skill_level_max
  end
  local TalentData = self:GetSubModuleSystem("TalentData")
  local template = TalentData ~= nil and TalentData:GetCharacterTalentTemplateData(aggregate_data.character_id, true) or nil
  local node_template = template ~= nil and template.SkillNodeTemplateMap[node_id] or nil
  local node_data = aggregate_data.talent_data.SkillNodeMap[node_id]
  if node_template == nil then
    return nil, nil
  end
  if node_data == nil then
    return nil, nil
  end
  return node_template.SkillInitLevel + node_data.Level + node_data.ExtraLevel, node_template.SkillInitLevel + node_template.MaxLevel + node_data.ExtraLevel
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillInfo(inst_id, node_id, out_skill_info)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeSkillInfo(inst_id, node_id, out_skill_info) or nil
end
function SM_Common_PlayerDetailData:GetSkillGrowthTemplateData(skill_id, try)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetSkillGrowthTemplateData(skill_id, try) or nil
end
function SM_Common_PlayerDetailData:GetCharacterSkillIDByType(character_id, skill_type)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterSkillIDByType(character_id, skill_type) or nil
end
function SM_Common_PlayerDetailData:GetCharacterSkillIDList(character_id, out_skill_id_list, need_sort)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterSkillIDList(character_id, out_skill_id_list, need_sort) or nil
end
function SM_Common_PlayerDetailData:GetCharacterSkillLevel(inst_id, skill_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData_2, _v2
  if aggregate_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    _v2 = TalentData_2 == nil and 0 or TalentData_2:GetCharacterSkillLevel(inst_id, skill_id) or 0
    return _v2
  end
  if aggregate_data.talent_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    _v2 = TalentData_2 == nil and 0 or TalentData_2:GetCharacterSkillLevel(inst_id, skill_id) or 0
    return _v2
  end
  local TalentData = self:GetSubModuleSystem("TalentData")
  local template = TalentData ~= nil and TalentData:GetCharacterTalentTemplateData(aggregate_data.character_id, true) or nil
  for node_id, node_template in pairs(template == nil and {} or template.SkillNodeTemplateMap or {}) do
    if node_template.SkillID == skill_id then
      local node_data = aggregate_data.talent_data.SkillNodeMap[node_id]
      local _v0 = node_template.SkillInitLevel
      local _v1
      if node_data == nil then
        _v1 = 0
        return _v0 + _v1
      end
      _v1 = node_data.Level + node_data.ExtraLevel
      if _v1 then
        return _v0 + _v1
      end
      _v1 = 0
      return _v0 + _v1
    end
  end
  return 0
end
function SM_Common_PlayerDetailData:GetCharacterSkillLevelByType(inst_id, skill_type, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData_2, _v2
  if aggregate_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    _v2 = TalentData_2 == nil and 0 or TalentData_2:GetCharacterSkillLevelByType(inst_id, skill_type) or 0
    return _v2
  end
  if aggregate_data.talent_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    _v2 = TalentData_2 == nil and 0 or TalentData_2:GetCharacterSkillLevelByType(inst_id, skill_type) or 0
    return _v2
  end
  local TalentData = self:GetSubModuleSystem("TalentData")
  local template = TalentData ~= nil and TalentData:GetCharacterTalentTemplateData(aggregate_data.character_id, true) or nil
  for node_id, node_template in pairs(template == nil and {} or template.SkillNodeTemplateMap or {}) do
    if node_template.SkillType == skill_type then
      local node_data = aggregate_data.talent_data.SkillNodeMap[node_id]
      local _v0 = node_template.SkillInitLevel
      local _v1
      if node_data == nil then
        _v1 = 0
        return _v0 + _v1
      end
      _v1 = node_data.Level + node_data.ExtraLevel
      if _v1 then
        return _v0 + _v1
      end
      _v1 = 0
      return _v0 + _v1
    end
  end
  return 0
end
function SM_Common_PlayerDetailData:GetCharacterSkillDataForBattle(inst_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  if aggregate_data == nil then
    local TalentData = self:GetSubModuleSystem("TalentData")
    return TalentData ~= nil and TalentData:GetCharacterSkillDataForBattle(inst_id) or nil
  end
  return aggregate_data.skill_data_list
end
function SM_Common_PlayerDetailData:CollectCharacterSkillAffixIDList(inst_id, out_affix_id_list, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local TalentData_2, _v0
  if aggregate_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    _v0 = TalentData_2 ~= nil and TalentData_2:CollectCharacterSkillAffixIDList(inst_id, out_affix_id_list) or nil
    return _v0
  end
  if aggregate_data.talent_data == nil then
    TalentData_2 = self:GetSubModuleSystem("TalentData")
    _v0 = TalentData_2 ~= nil and TalentData_2:CollectCharacterSkillAffixIDList(inst_id, out_affix_id_list) or nil
    return _v0
  end
  if not out_affix_id_list then
    out_affix_id_list = {}
  end
  local TalentData = self:GetSubModuleSystem("TalentData")
  local template = TalentData ~= nil and TalentData:GetCharacterTalentTemplateData(aggregate_data.character_id, true) or nil
  for node_id, node_template in pairs(template == nil and {} or template.SkillNodeTemplateMap or {}) do
    local node_data = aggregate_data.talent_data.SkillNodeMap[node_id]
    local level = node_template.SkillInitLevel
    if level < 1 then
      if node_data ~= nil then
        level = node_data.Level + node_data.ExtraLevel
      end
    end
    if 0 < level then
      for _k0, affix_id in ipairs(node_template.SkillAffixIDList or {}) do
        if _SP.FindValueKeyInTbl(out_affix_id_list, affix_id) == nil then
          out_affix_id_list[#out_affix_id_list + 1] = affix_id
        end
      end
    end
  end
  return out_affix_id_list
end
function SM_Common_PlayerDetailData:GetTalentNodeAttributeType(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeAttributeType(inst_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeAttributeDisplayData(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeAttributeDisplayData(inst_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterSkillLevelUpCost()
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetSkillLevelUpCost() or nil
end
function SM_Common_PlayerDetailData:IsTalentNodeCanLevelUp(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsNodeCanLevelUp(inst_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeUnlockCount(inst_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeUnlockCount(inst_id) or 0
end
function SM_Common_PlayerDetailData:ChooseTalentNodeToUnlock(inst_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:ChooseNodeToUnlock(inst_id) or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeTotalCount(template_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeTotalCount(template_id) or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeTotalCountByCharacter(inst_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeTotalCountByCharacter(inst_id) or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeName(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeName(inst_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeTypeName(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeTypeName(inst_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeDesc(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeDesc(inst_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeBriefDesc(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeBriefDesc(inst_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeIconPath(inst_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeIconPath(inst_id, node_id) or nil
end
function SM_Common_PlayerDetailData:RegisterTalentNodeUnlockDelegate(lua_object, callback, ...)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and -1 or TalentData:RegisterNodeUnlockDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterTalentNodeUnlockDelegate(bind_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData ~= nil then
    TalentData:UnRegisterNodeUnlockDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterTalentNodeLevelUpDelegate(lua_object, callback, ...)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and -1 or TalentData:RegisterNodeLevelUpDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterTalentNodeLevelUpDelegate(bind_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData ~= nil then
    TalentData:UnRegisterNodeLevelUpDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterTalentDataChangedDelegate(lua_object, callback, ...)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and -1 or TalentData:RegisterTalentDataChangedDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterTalentDataChangedDelegate(bind_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData ~= nil then
    TalentData:UnRegisterTalentDataChangedDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:GetCharacterTalentTemplateIDFromTable(character_id, try)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterTalentTemplateIDFromTable(character_id, try) or nil
end
function SM_Common_PlayerDetailData:IsSkillTalentNodeFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsSkillNodeFromTable(character_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsAttributeTalentNodeFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  local _v0
  if TalentData == nil then
    _v0 = false
  else
    _v0 = TalentData:IsAttributeNodeFromTable(character_id, node_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillIDFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeSkillIDFromTable(character_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillTypeFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeSkillTypeFromTable(character_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeMaxLevelFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeMaxLevelFromTable(character_id, node_id) or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeSkillLevelFromTable(character_id, node_id, node_level)
  local TalentData = self:GetSubModuleSystem("TalentData")
  if TalentData == nil then
    return nil, nil
  end
  return TalentData:GetNodeSkillLevelFromTable(character_id, node_id, node_level)
end
function SM_Common_PlayerDetailData:GetTalentNodeAttributeTypeFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeAttributeTypeFromTable(character_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeAttributeDisplayDataFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeAttributeDisplayDataFromTable(character_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeNameFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeNameFromTable(character_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeTypeNameFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeTypeNameFromTable(character_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeDescFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeDescFromTable(character_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeBriefDescFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and "" or TalentData:GetNodeBriefDescFromTable(character_id, node_id) or ""
end
function SM_Common_PlayerDetailData:GetTalentNodeIconPathFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeIconPathFromTable(character_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeParentListFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeParentListFromTable(character_id, node_id) or nil
end
function SM_Common_PlayerDetailData:GetTalentNodeUnlockLevelFromTable(character_id, node_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeUnlockLevelFromTable(character_id, node_id) or math.huge
end
function SM_Common_PlayerDetailData:GetTalentNodeTotalCountByCharacterFromTable(character_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData == nil and 0 or TalentData:GetNodeTotalCountByCharacterFromTable(character_id) or 0
end
function SM_Common_PlayerDetailData:GetTalentNodeIDBySkillIDFromTable(character_id, skill_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetNodeIDBySkillIDFromTable(character_id, skill_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterAttackIconPathFromTable(character_id, weapon_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterAttackIconPathFromTable(character_id, weapon_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterStrafeIconPathFromTable(character_id, weapon_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterStrafeIconPathFromTable(character_id, weapon_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterUltimateIconPathFromTable(character_id, weapon_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterUltimateIconPathFromTable(character_id, weapon_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterSkillIconAvailableListFromTable(character_id, weapon_id)
  local TalentData = self:GetSubModuleSystem("TalentData")
  return TalentData ~= nil and TalentData:GetCharacterSkillIconAvailableListFromTable(character_id, weapon_id) or nil
end
function SM_Common_PlayerDetailData:Request_MotiveEquip(unique_id, inst_id)
  self.CharacterDataSystem:Request_EquipMotive(inst_id, unique_id)
end
function SM_Common_PlayerDetailData:Request_MotiveUnEquip(inst_id)
  self.CharacterDataSystem:Request_UnEquipMotive(inst_id)
end
function SM_Common_PlayerDetailData:Request_MotiveLevelUp(unique_id, cost_item_list, local_resp)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:Request_LevelUp(unique_id, cost_item_list, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_MotiveLevelBreak(unique_id, local_resp)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:Request_LevelBreak(unique_id, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetConstCostCountMax()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:GetConstCostCountMax()
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_MotiveRefineUp(target_unique_id, cost_unique_id_list, local_resp)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:Request_RefineUp(target_unique_id, cost_unique_id_list, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_MotiveLock(unique_id, lock_state, local_resp)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:Request_Lock(unique_id, lock_state, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_MotiveDecompose(unique_id_list, local_resp)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:Request_Decompose(unique_id_list, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_MotiveChangeSkin(motive_unique_id, skin_id, local_resp)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:Request_ChangeSkin(motive_unique_id, skin_id, local_resp) or false
end
function SM_Common_PlayerDetailData:GetMotiveIDByItemID(item_id, try)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetMotiveIDByItemID(item_id, try) or nil
end
function SM_Common_PlayerDetailData:GetItemIDByMotiveID(motive_id, try)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetItemIDByMotiveID(motive_id, try) or nil
end
function SM_Common_PlayerDetailData:GetMotiveData(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetMotiveData(motive_unique_id) or nil
end
function SM_Common_PlayerDetailData:HasMotiveData(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:HasMotiveData(motive_unique_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetAllMotiveDataMap()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllMotiveDataMap() or nil
end
function SM_Common_PlayerDetailData:GetAllTempMotiveDataMap()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllTempMotiveDataMap() or nil
end
function SM_Common_PlayerDetailData:GetAllMotiveDataList(out_motive_data_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllMotiveDataList(out_motive_data_list) or nil
end
function SM_Common_PlayerDetailData:GetMotiveItemData(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetMotiveItemData(motive_unique_id) or nil
end
function SM_Common_PlayerDetailData:GetAllMotiveItemDataMap()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllMotiveItemDataMap() or nil
end
function SM_Common_PlayerDetailData:GetAllMotiveItemDataList(out_motive_item_data_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllMotiveItemDataList(out_motive_item_data_list) or nil
end
function SM_Common_PlayerDetailData:GetAllTempMotiveDataList(out_motive_data_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllTempMotiveDataList(out_motive_data_list) or nil
end
function SM_Common_PlayerDetailData:GetMotiveCount(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMotiveCount(motive_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveUnlockCount()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMotiveUnlockCount() or 0
end
function SM_Common_PlayerDetailData:GetCharacterMotiveData(inst_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  if aggregate_data == nil then
    local MotiveData = self:GetSubModuleSystem("MotiveData")
    return MotiveData ~= nil and MotiveData:GetCharacterMotiveData(inst_id) or nil
  end
  return aggregate_data.motive_data
end
function SM_Common_PlayerDetailData:GetAllCharacterMotiveDataMap()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllCharacterMotiveDataMap() or nil
end
function SM_Common_PlayerDetailData:GetAllCharacterMotiveDataList(include_temp_motive_data, out_character_motive_data_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAllCharacterMotiveDataList(include_temp_motive_data, out_character_motive_data_list) or nil
end
function SM_Common_PlayerDetailData:GetMotiveOwnerInstID(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetOwnerInstID(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:GetAffixesFromMotive(inst_id_list, data_source, override_source, out_affix_map)
  local result = out_affix_map or {}
  local motive_effect_table = _SP.DataManager:GetTable(_SP.DataManager.DBConfig.TableType.P_MotiveEffectTable)
  if type(inst_id_list) == "table" then
    if motive_effect_table == nil then
      return result
    end
    for _k0, inst_id in pairs(inst_id_list) do
      local character_data = self:GetCharacterData(inst_id, data_source, true, override_source)
      local motive_data = self:GetCharacterMotiveData(inst_id, data_source, override_source)
      if character_data ~= nil then
        if motive_data ~= nil then
          if character_data.Identity_Type == motive_data.Identity then
            local effect_config = motive_effect_table[motive_data.EffectID]
            if effect_config ~= nil then
              result[inst_id] = _SP.CopyTable(effect_config.AffixID, {})
            end
          end
        end
      end
    end
    return result
  end
  return result
end
function SM_Common_PlayerDetailData:BuildMotivePreviewData(item_id, level, refine)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:BuildPreviewData(item_id, level, refine) or nil
end
function SM_Common_PlayerDetailData:BuildMotiveMaxPreviewData(item_id, refine)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:BuildMaxPreviewData(item_id, refine) or nil
end
function SM_Common_PlayerDetailData:GetMotiveAttributeDataMap(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAttributeDataMap(motive_unique_id) or nil
end
function SM_Common_PlayerDetailData:GetMotiveAttributeValueMap(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetAttributeValueMap(motive_unique_id) or nil
end
function SM_Common_PlayerDetailData:GetMotiveInitAttributeDataMap(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetInitAttributeDataMap(motive_id) or nil
end
function SM_Common_PlayerDetailData:GetMotiveInitAttributeValueMap(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetInitAttributeValueMap(motive_id) or nil
end
function SM_Common_PlayerDetailData:GetMotiveLevelUpAttribute(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetLevelUpAttribute(motive_unique_id) or nil
end
function SM_Common_PlayerDetailData:GetMotiveLevelUpAttributeByTableID(motive_id, level, break_level, refine_level)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetLevelUpAttributeByTableID(motive_id, level, break_level, refine_level) or nil
end
function SM_Common_PlayerDetailData:GetMotiveLevelUpAttributeDifference(motive_unique_id, level_to, changed_only)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetLevelUpAttributeDifference(motive_unique_id, level_to, changed_only) or nil
end
function SM_Common_PlayerDetailData:GetMotiveLevelUpAttributeDifferenceByTableID(motive_id, break_level, refine_level, level_to, level_from, changed_only)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetLevelUpAttributeDifferenceByTableID(motive_id, break_level, refine_level, level_to, level_from, changed_only) or nil
end
function SM_Common_PlayerDetailData:GetMotiveBreakUpAttributeDifference(motive_unique_id, changed_only)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetBreakUpAttributeDifference(motive_unique_id, changed_only) or nil
end
function SM_Common_PlayerDetailData:GetBreakUpAttributeDifferenceByTableID(motive_id, level, refine_level, break_level_to, break_level_from, changed_only)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetBreakUpAttributeDifferenceByTableID(motive_id, level, refine_level, break_level_to, break_level_from, changed_only) or nil
end
function SM_Common_PlayerDetailData:GetMotiveExp(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetExp(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveMaxExp(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMaxExp(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveMaxExpInternal(rare, level)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMaxExpInternal(rare, level) or 0
end
function SM_Common_PlayerDetailData:GetMotiveLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetLevel(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetAfterBreakMaxLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetAfterBreakMaxLevel(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveMinLevel()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetMinLevel() or 1
end
function SM_Common_PlayerDetailData:GetMotiveMaxLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetMaxLevel(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveMaxLevelByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetMaxLevelByTableID(motive_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveCurrentMaxLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetCurrentMaxLevel(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveCurrentMaxLevelByTableID(motive_id, break_level)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetCurrentMaxLevelByTableID(motive_id, break_level) or 1
end
function SM_Common_PlayerDetailData:GetMotiveLevelUpCurrencyID()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetLevelUpCurrencyID() or 0
end
function SM_Common_PlayerDetailData:GetMotiveExpItemList()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetExpItemList() or nil
end
function SM_Common_PlayerDetailData:GetMotiveExpItemListIncludingMotive(rare, count_max)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and {} or MotiveData:GetExpItemListIncludingMotive(rare, count_max) or {}
end
function SM_Common_PlayerDetailData:GetMotiveRecycleExp(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetRecycleExp(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveRecycleExpByTableID(rare, level)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetRecycleExpByTableID(rare, level) or 0
end
function SM_Common_PlayerDetailData:GetMotiveAutoMatchExpItem(motive_unique_id, count_max, rare_max, out_cost_item_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return nil, 0
  end
  local cost_item_list, spill_exp = MotiveData:GetAutoMatchExpItem(motive_unique_id, count_max, rare_max, out_cost_item_list)
  return cost_item_list, spill_exp
end
function SM_Common_PlayerDetailData:GetMotiveAutoMatchExpItemByTableID(rare, exp, level, level_max, count_max, rare_max)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return nil, 0
  end
  local cost_item_list, spill_exp = MotiveData:GetAutoMatchExpItemByTableID(rare, exp, level, level_max, count_max, rare_max)
  return cost_item_list, spill_exp
end
function SM_Common_PlayerDetailData:GetMotiveDestLevelByExpItem(motive_unique_id, cost_item_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return nil, nil, nil, nil
  end
  local total_exp, currency_count, dest_level, dest_exp = MotiveData:GetDestLevelByExpItem(motive_unique_id, cost_item_list)
  return total_exp, currency_count, dest_level, dest_exp
end
function SM_Common_PlayerDetailData:GetMotiveDestLevelByExpItemByTableID(rare, exp, level, level_max, cost_item_list)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return nil, nil, nil, nil
  end
  local total_exp, currency_count, dest_level, dest_exp = MotiveData:GetDestLevelByExpItemByTableID(rare, exp, level, level_max, cost_item_list)
  return total_exp, currency_count, dest_level, dest_exp
end
function SM_Common_PlayerDetailData:GetMotiveBreakLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetBreakLevel(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveMinBreakLevel()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMinBreakLevel() or 0
end
function SM_Common_PlayerDetailData:GetMotiveMaxBreakLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMaxBreakLevel(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveMaxBreakLevelByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMaxBreakLevelByTableID(motive_id) or 0
end
function SM_Common_PlayerDetailData:GetMotiveBreakNeedWorldLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetBreakNeedWorldLevel(motive_unique_id) or math.huge
end
function SM_Common_PlayerDetailData:GetMotiveBreakNeedWorldLevelByTableID(motive_id, break_level)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetBreakNeedWorldLevelByTableID(motive_id, break_level) or math.huge
end
function SM_Common_PlayerDetailData:GetMotiveBreakUpCost(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return nil, nil
  end
  local cost_items, cost_currency = MotiveData:GetBreakUpCost(motive_unique_id)
  return cost_items, cost_currency
end
function SM_Common_PlayerDetailData:GetMotiveBreakUpCostByTableID(motive_id, break_level)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return nil, nil
  end
  local cost_items, cost_currency = MotiveData:GetBreakUpCostByTableID(motive_id, break_level)
  return cost_items, cost_currency
end
function SM_Common_PlayerDetailData:IsMotiveNeedBreak(motive_unique_id, print_warn)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsNeedBreak(motive_unique_id, print_warn)
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsMotiveReachBreakWorldLevel(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsReachBreakWorldLevel(motive_unique_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsMotiveBreakCostEnough(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsBreakCostEnough(motive_unique_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsMotiveCanBreak(motive_unique_id, print_warn)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsCanBreak(motive_unique_id, print_warn)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetMotiveBreakLevelShowMax()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 6 or MotiveData:GetBreakLevelShowMax() or 6
end
function SM_Common_PlayerDetailData:GetMotiveCultivationStage(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "Complete" or MotiveData:GetCultivationStage(motive_unique_id) or "Complete"
end
function SM_Common_PlayerDetailData:GetMotiveRefine(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetRefine(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveMinRefine()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetMinRefine() or 1
end
function SM_Common_PlayerDetailData:GetMotiveMaxRefine(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetMaxRefine(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveMaxRefineByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetMaxRefineByTableID(motive_id) or 1
end
function SM_Common_PlayerDetailData:IsMotiveCanBeRefineCost(cost_motive_unique_id, target_motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsCanBeRefineCost(cost_motive_unique_id, target_motive_unique_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetMotiveRefineUpCostCandidates(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and {} or MotiveData:GetRefineUpCostCandidates(motive_unique_id) or {}
end
function SM_Common_PlayerDetailData:GetMotiveRefineUpCostPlan(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and {} or MotiveData:GetRefineUpCostPlan(motive_unique_id) or {}
end
function SM_Common_PlayerDetailData:GetMotiveReachableMaxRefine(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 1 or MotiveData:GetReachableMaxRefine(motive_unique_id) or 1
end
function SM_Common_PlayerDetailData:GetMotiveSkinID(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and 0 or MotiveData:GetMotiveSkinID(motive_unique_id) or 0
end
function SM_Common_PlayerDetailData:IsMotiveCanLevelUp(motive_unique_id, print_warn)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsCanLevelUp(motive_unique_id, print_warn) or false
end
function SM_Common_PlayerDetailData:IsMotiveCanExtraBreak(motive_unique_id, print_warn)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsCanExtraBreak(motive_unique_id, print_warn) or false
end
function SM_Common_PlayerDetailData:IsMotiveSkinUsable(motive_unique_id, skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsMotiveSkinUsable(motive_unique_id, skin_id) or false
end
function SM_Common_PlayerDetailData:IsMotiveSkinHasBackgroundDesc(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsSkinHasBackgroundDesc(skin_id) or skin_id == 0
end
function SM_Common_PlayerDetailData:GetMotiveSkinBackgroundDesc(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetSkinBackgroundDesc(skin_id) or -1
end
function SM_Common_PlayerDetailData:IsMotiveSkinHasIcon(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsSkinHasIcon(skin_id) or skin_id == 0
end
function SM_Common_PlayerDetailData:GetMotiveSkinIcon(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetSkinIcon(skin_id) or ""
end
function SM_Common_PlayerDetailData:IsMotiveSkinHasSurface(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsSkinHasSurface(skin_id) or skin_id == 0
end
function SM_Common_PlayerDetailData:GetMotiveSkinSurface(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetSkinSurface(skin_id) or ""
end
function SM_Common_PlayerDetailData:IsMotiveSkinHasArtwork(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:IsSkinHasArtwork(skin_id) or skin_id == 0
end
function SM_Common_PlayerDetailData:GetMotiveSkinArtwork(skin_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetSkinArtwork(skin_id) or ""
end
function SM_Common_PlayerDetailData:GetCharacterMotiveFilterMap(inst_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetCharacterMotiveFilterMap(inst_id) or nil
end
function SM_Common_PlayerDetailData:SetCharacterMotiveFilterMap(inst_id, identity_type_map)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:SetCharacterMotiveFilterMap(inst_id, identity_type_map)
  end
end
function SM_Common_PlayerDetailData:MakeCharacterMotiveDataFilter()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:MakeCharacterMotiveDataFilter() or nil
end
function SM_Common_PlayerDetailData:GetBagMotiveFilterMap()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:GetBagMotiveFilterMap() or nil
end
function SM_Common_PlayerDetailData:SetBagMotiveFilterMap(identity_type_map)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:SetBagMotiveFilterMap(identity_type_map)
  end
end
function SM_Common_PlayerDetailData:MakeBagMotiveDataFilter()
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:MakeBagMotiveDataFilter() or nil
end
function SM_Common_PlayerDetailData:GetMotiveSortInfo(entry_type)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return _SP.DataManager.DataEnumTypeConfig.MotiveSortType.Rare, _SP.DataManager.DataEnumTypeConfig.MotiveSortOrder.Descending
  end
  local type_2, order = MotiveData:GetMotiveSortInfo(entry_type)
  return type_2, order
end
function SM_Common_PlayerDetailData:SetMotiveSortInfo(entry_type, sort_type, sort_order)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:SetMotiveSortInfo(entry_type, sort_type, sort_order)
  end
end
function SM_Common_PlayerDetailData:MakeMotiveDataSorter(entry_type, inst_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData ~= nil and MotiveData:MakeMotiveDataSorter(entry_type, inst_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterMotiveSortInfo()
  local type_2, order = self:GetMotiveSortInfo(_SP.DataManager.DataEnumTypeConfig.MotiveEntryType.Character)
  return type_2, order
end
function SM_Common_PlayerDetailData:SetCharacterMotiveSortInfo(type_2, order)
  self:SetMotiveSortInfo(_SP.DataManager.DataEnumTypeConfig.MotiveEntryType.Character, type_2, order)
end
function SM_Common_PlayerDetailData:MakeCharacterMotiveDataSorter(inst_id)
  return self:MakeMotiveDataSorter(_SP.DataManager.DataEnumTypeConfig.MotiveEntryType.Character, inst_id)
end
function SM_Common_PlayerDetailData:GetBagMotiveSortInfo()
  local type_2, order = self:GetMotiveSortInfo(_SP.DataManager.DataEnumTypeConfig.MotiveEntryType.Bag)
  return type_2, order
end
function SM_Common_PlayerDetailData:SetBagMotiveSortInfo(type_2, order)
  self:SetMotiveSortInfo(_SP.DataManager.DataEnumTypeConfig.MotiveEntryType.Bag, type_2, order)
end
function SM_Common_PlayerDetailData:MakeBagMotiveDataSorter()
  return self:MakeMotiveDataSorter(_SP.DataManager.DataEnumTypeConfig.MotiveEntryType.Bag)
end
function SM_Common_PlayerDetailData:IsMotiveCanDecompose(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsCanDecompose(motive_unique_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:RegisterMotiveAddDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterAddDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveAddDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterAddDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveDataChangedDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterMotiveDataChangedDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveDataChangedDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterMotiveDataChangedDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveRemoveDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterRemoveDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveRemoveDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterRemoveDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveItemDataAddDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterMotiveItemDataAddDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveItemDataAddDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterMotiveItemDataAddDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveItemDataRemoveDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterMotiveItemDataRemoveDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveItemDataRemoveDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterMotiveItemDataRemoveDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveLevelUpDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterLevelUpDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveLevelUpDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterLevelUpDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveBreakUpDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterBreakUpDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveBreakUpDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterBreakUpDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveRefineUpDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterRefineUpDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveRefineUpDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterRefineUpDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveLockDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterLockDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveLockDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterLockDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveDecomposeDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterDecomposeDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveDecomposeDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterDecomposeDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveSkinChangedDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterMotiveSkinChangedDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveSkinChangedDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterMotiveSkinChangedDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterMotiveSkinUnlockDelegate(lua_object, callback, ...)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:RegisterMotiveSkinUnlockDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterMotiveSkinUnlockDelegate(bind_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData ~= nil then
    MotiveData:UnRegisterMotiveSkinUnlockDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:GetMotiveName(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveName(motive_unique_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveNameByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveNameByTableID(motive_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveRare(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveRare(motive_unique_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveRareFromTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveRareFromTableID(motive_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveIdentity(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveIdentity(motive_unique_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveIdentityFromTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveIdentityFromTableID(motive_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveType(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveType(motive_unique_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveTypeFromTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveTypeFromTableID(motive_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveDesc(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveDesc(motive_unique_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveDescByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveDescByTableID(motive_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveTypeDesc(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveTypeDesc(motive_unique_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveTypeDescByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveTypeDescByTableID(motive_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveIconPath(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveIconPath(motive_unique_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveIconPathByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveIconPathByTableID(motive_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveSurfacePath(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveSurfacePath(motive_unique_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveSurfacePathByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveSurfacePathByTableID(motive_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveArtworkPath(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveArtworkPath(motive_unique_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveArtworkPathByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveArtworkPathByTableID(motive_id) or ""
end
function SM_Common_PlayerDetailData:GetMotivePortraitPath(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotivePortraitPath(motive_unique_id) or ""
end
function SM_Common_PlayerDetailData:GetMotivePortraitPathByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotivePortraitPathByTableID(motive_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveAcquireMoviePath(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveAcquireMoviePath(motive_unique_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveAcquireMoviePathByTableID(motive_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and "" or MotiveData:GetMotiveAcquireMoviePathByTableID(motive_id) or ""
end
function SM_Common_PlayerDetailData:GetMotiveEffectName(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveEffectName(motive_unique_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveEffectNameByTableID(motive_effect_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  return MotiveData == nil and -1 or MotiveData:GetMotiveEffectNameByTableID(motive_effect_id) or -1
end
function SM_Common_PlayerDetailData:GetMotiveEffectDesc(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return -1, {}
  end
  local trans_index, params = MotiveData:GetMotiveEffectDesc(motive_unique_id)
  return trans_index, params
end
function SM_Common_PlayerDetailData:GetMotiveEffectDescByTableID(motive_effect_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return -1, {}
  end
  local trans_index, params = MotiveData:GetMotiveEffectDescByTableID(motive_effect_id)
  return trans_index, params
end
function SM_Common_PlayerDetailData:GetMotiveEffectDescByTableIDAndRefine(motive_id, refine)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  if MotiveData == nil then
    return -1, {}
  end
  local trans_index, params = MotiveData:GetMotiveEffectDescByTableIDAndRefine(motive_id, refine)
  return trans_index, params
end
function SM_Common_PlayerDetailData:IsCanShowDecompose(motive_unique_id)
  local MotiveData = self:GetSubModuleSystem("MotiveData")
  local _v0
  if MotiveData == nil then
    _v0 = false
  else
    _v0 = MotiveData:IsCanShowDecompose(motive_unique_id)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetMainRoleIndexInTeam()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return -1
  end
  return TeamData:GetMainRoleIndexInTeam() or -1
end
function SM_Common_PlayerDetailData:GetCurrentTeamList()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:GetCurrentTeamCharacterIDs()
end
function SM_Common_PlayerDetailData:IsTempTeam()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return false
  end
  return TeamData:IsTempTeam() or false
end
function SM_Common_PlayerDetailData:GetCurrentTeamID()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurrentTeamID() or nil
end
function SM_Common_PlayerDetailData:GetCurrentTeamInstIDList()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurrentTeamCharacterIDs() or nil
end
function SM_Common_PlayerDetailData:GetTeamInstIDConst(TeamID)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetTeamInstIDConst(TeamID) or nil
end
function SM_Common_PlayerDetailData:IsCharacterInCurrentTeam(inst_id)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:IsCharacterInCurrentTeam(inst_id) or false
end
function SM_Common_PlayerDetailData:GetCurTeamData_Temp(team_type, team_src)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurTeamData_Temp(team_type, team_src) or nil
end
function SM_Common_PlayerDetailData:GetCurrentCharacterTeamIDs_Temp(team_type, teamIndex)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurrentCharacterTeamIDs_Temp(team_type, teamIndex) or nil
end
function SM_Common_PlayerDetailData:GetCurrentCharacterTeamIDsConst_Temp(team_type, teamIndex)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurrentCharacterTeamIDsConst_Temp(team_type, teamIndex) or nil
end
function SM_Common_PlayerDetailData:GetCurrentTeamCharacterInstIDsConst()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurrentTeamCharacterIDsConst() or nil
end
function SM_Common_PlayerDetailData:GetCurrentTeamCharacterCIDsConst()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurrentTeamCharacterCharacterIDsConst() or nil
end
function SM_Common_PlayerDetailData:IsNormalTeam()
  local TeamData = self:GetSubModuleSystem("TeamData")
  local _v0
  if TeamData == nil then
    _v0 = false
  else
    _v0 = TeamData:IsNormalTeam()
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetCurTeamTemporaryLiquid()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurTeamTemporaryLiquid() or nil
end
function SM_Common_PlayerDetailData:RegisterOnTemporary_Liquid_Pool_Change(lua_object, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData == nil and -1 or TeamData:RegisterOnTemporary_Liquid_Pool_Change(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnTemporary_Liquid_Pool_Change(bind_id)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:UnRegisterOnTemporary_Liquid_Pool_Change(bind_id)
  end
end
function SM_Common_PlayerDetailData:CheckCanEnterDungeon(team_type, teamIndex)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:CheckCanEnterDungeon(team_type, teamIndex) or false
end
function SM_Common_PlayerDetailData:GetCurTeamTmpCharacters()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetCurTeamTmpCharacters() or nil
end
function SM_Common_PlayerDetailData:GetTmpCharacterTableByID(ID)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetTmpCharacterTableByID(ID) or nil
end
function SM_Common_PlayerDetailData:GetTmpCharacterDataBy_CharacterID(CharacterID)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetTmpCharacterDataBy_CharacterID(CharacterID) or nil
end
function SM_Common_PlayerDetailData:GetTmpCharacterDataBy_InstID(InstID)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetTmpCharacterDataBy_InstID(InstID) or nil
end
function SM_Common_PlayerDetailData:RegisterTmpTeamChange(lua_object, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData == nil and -1 or TeamData:RegisterTmpTeamChange(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterTmpTeamChange(bind_id)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:UnRegisterTmpTeamChange(bind_id)
  end
end
function SM_Common_PlayerDetailData:SetMainRoleToCurTeam()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:SetMainRoleToCurTeam()
  end
end
function SM_Common_PlayerDetailData:RegisterLAChangeCharacter(lua_object, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData == nil and -1 or TeamData:RegisterChangeCharacterLAChange(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterLAChangeCharacter(bind_id)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:UnRegisterChangeCharacterLAChange(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterOnTmpTeamCharacterChange(luaobject, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData == nil and -1 or TeamData:RegisterOnTmpTeamCharacterChange(luaobject, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnTmpTeamCharacterChange(bind_id)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:UnRegisterOnTmpTeamCharacterChange(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterOnMainCharacterChange(lua_object, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData == nil and -1 or TeamData:RegisterOnMainCharacterChange(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnMainCharacterChange(bind_id)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:UnRegisterOnMainCharacterChange(bind_id)
  end
end
function SM_Common_PlayerDetailData:GetMainCharacterInfo()
  local TeamData = self:GetSubModuleSystem("TeamData")
  return TeamData ~= nil and TeamData:GetMainCharacterInfo() or nil
end
function SM_Common_PlayerDetailData:GM_SetCharacterToTeam(characterid, slot)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:GM_SetCharacterToTeam(characterid, slot)
  end
end
function SM_Common_PlayerDetailData:GetTeamByTypeAndID(team_type, team_ids)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData then
    return TeamData:GetTeamByTypeAndID(team_type, team_ids)
  end
  return nil
end
function SM_Common_PlayerDetailData:GM_SetCharacterToTeamNew(slot, characterID)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:GM_SetCharacterToTeamNew(slot, characterID)
  end
end
function SM_Common_PlayerDetailData:GetCurrentTeamType()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:GetCurrentTeamType()
end
function SM_Common_PlayerDetailData:GetCurTeamID()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:GetCurTeamID()
end
function SM_Common_PlayerDetailData:GetCurrentTeamID()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:GetCurrentTeamID()
end
function SM_Common_PlayerDetailData:GetCurrentTeamData()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData then
    return TeamData:GetCurrentTeamData()
  end
  return nil
end
function SM_Common_PlayerDetailData:SetTeamCharacterIDList(teamIndex, character_inst_id_list, teamType)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData then
    return TeamData:SetTeamCharacterIDList(teamIndex, character_inst_id_list, teamType)
  end
  return nil
end
function SM_Common_PlayerDetailData:ActiveClientCharacterTeam(showBlackScreen, Transform, Npc)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:ChangeToClientTeam(showBlackScreen, Transform, Npc)
  end
end
function SM_Common_PlayerDetailData:DeActiveClientCharacterTeam(showBlackScreen)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:DeActiveClientCharacterTeam(showBlackScreen)
  end
end
function SM_Common_PlayerDetailData:RegisterOnActiveClientCharacterTeam(luaobject, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:RegisterOnActiveClientCharacterTeam(luaobject, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnActiveClientCharacterTeam(bindId)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:UnRegisterOnActiveClientCharacterTeam(bindId)
end
function SM_Common_PlayerDetailData:RegisterOnDeActiveClientCharacterTeam(luaobject, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:RegisterOnDeActiveClientCharacterTeam(luaobject, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnDeActiveClientCharacterTeam(bindId)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:UnRegisterOnDeActiveClientCharacterTeam(bindId)
end
function SM_Common_PlayerDetailData:RequestTeamData(waitingList)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:RequestTeamData(waitingList)
  end
end
function SM_Common_PlayerDetailData:IsActiveCharacterMain()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return false
  end
  return TeamData:IsActiveCharacterMain()
end
function SM_Common_PlayerDetailData:RegisterOnTeamRoleCreated(luaobject, callback, ...)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return
  end
  return TeamData:RegisterOnTeamRoleCreated(luaobject, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterOnTeamRoleCreated(bindId)
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData ~= nil then
    TeamData:UnRegisterOnTeamRoleCreated(bindId)
  end
end
function SM_Common_PlayerDetailData:IsClientCharacterTeam()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return false
  end
  return TeamData:IsClientCharacterTeam()
end
function SM_Common_PlayerDetailData:GetLastCharacterSlot()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return 0
  end
  return TeamData:GetLastCharacterSlot()
end
function SM_Common_PlayerDetailData:GetCurrentMainRoleIDInTeam()
  local TeamData = self:GetSubModuleSystem("TeamData")
  if TeamData == nil then
    return 0
  end
  return TeamData:GetCurrentMainRoleIDInTeam()
end
function SM_Common_PlayerDetailData:RegisterSwitchTempTeamDelegate(lua_object, callback, ...)
  local TeamSwitchTempTeamData = self:GetSubModuleSystem("PddTempTeam")
  return TeamSwitchTempTeamData == nil and -1 or TeamSwitchTempTeamData:RegisterSwitchTempTeam(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterSwitchTempTeamDelegate(bind_id)
  local TeamSwitchTempTeamData = self:GetSubModuleSystem("PddTempTeam")
  if TeamSwitchTempTeamData ~= nil then
    TeamSwitchTempTeamData:UnRegisterSwitchTempTeam(bind_id)
  end
end
function SM_Common_PlayerDetailData:SwitchTempTeamFromLA(Param)
  local TeamSwitchTempTeamData = self:GetSubModuleSystem("PddTempTeam")
  if TeamSwitchTempTeamData ~= nil then
    TeamSwitchTempTeamData:SwitchTempTeamFromLA(Param)
  end
end
function SM_Common_PlayerDetailData:SwitchTempTeamToMainTeam(Param)
  local TeamSwitchTempTeamData = self:GetSubModuleSystem("PddTempTeam")
  if TeamSwitchTempTeamData ~= nil then
    TeamSwitchTempTeamData:SwitchTempTeamToMainTeam(Param)
  end
end
function SM_Common_PlayerDetailData:GetTeamGemDataConst_Tmp(TeamIndex, teamType)
  local GemData = self:GetSubModuleSystem("GemData")
  return GemData ~= nil and GemData:GetTeamGemDataConst_Tmp(TeamIndex, teamType) or nil
end
function SM_Common_PlayerDetailData:RegisterOnTmpTeamGemDataChange(lua_object, callback, ...)
  local GemData = self:GetSubModuleSystem("GemData")
  return GemData == nil and -1 or GemData:RegisterOnTmpTeamGemDataChange(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterOnTmpTeamGemDataChange(bind_id)
  local GemData = self:GetSubModuleSystem("GemData")
  if GemData ~= nil then
    GemData:UnRegisterOnTmpTeamGemDataChange(bind_id)
  end
end
function SM_Common_PlayerDetailData:Request_EquipmentWear(equipment_uid, character_inst_id, local_resp)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_Wear(equipment_uid, character_inst_id, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_EquipmentUnWear(equipment_uid, character_inst_id, local_resp)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_UnWear(equipment_uid, character_inst_id, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_EquipmentAutoWear(character_inst_id, out_equip_uid_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_AutoWear(character_inst_id, out_equip_uid_list)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_EquipmentLock(equipment_uid, lock_state, local_resp)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_Lock(equipment_uid, lock_state, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_EquipmentRefine(equipment_uid, cost_equipment_uid_list, cost_refine_material_count, local_resp)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_Refine(equipment_uid, cost_equipment_uid_list, cost_refine_material_count, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_EquipmentEnchant(equipment_uid, local_resp)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_Enchant(equipment_uid, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:Request_EquipmentEnchantConfirm(equipment_uid, enchant_slot, local_resp)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:Request_EnchantConfirm(equipment_uid, enchant_slot, local_resp)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetEquipmentIDByItemID(item_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentIDByItemID(item_id) or nil
end
function SM_Common_PlayerDetailData:GetItemIDByEquipmentID(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetItemIDByEquipmentID(equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentPublicTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentPublicTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentPublicConfig(equipment_tid, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentPublicConfig(equipment_tid, try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentClientTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentClientTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentClientConfig(equipment_tid, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentClientConfig(equipment_tid, try) or nil
end
function SM_Common_PlayerDetailData:IsMainEquipment(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:IsMainEquipment(equipment_tid)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineConfig(refine_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineConfig(refine_id, try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantPoolTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantPoolTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantPoolConfig(pool_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantPoolConfig(pool_id, try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantPublicTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantPublicTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantPublicConfig(enchant_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantPublicConfig(enchant_id, try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantClientTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantClientTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantClientConfig(enchant_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantClientConfig(enchant_id, try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentTable(try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentConfig(equipment_tid, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentConfig(equipment_tid, try) or nil
end
function SM_Common_PlayerDetailData:IsSubEquipment(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:IsSubEquipment(equipment_tid)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetSubEquipmentAttrGroupTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentAttrGroupTable(try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentAttrGroupConfig(attr_group_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentAttrGroupConfig(attr_group_id, try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentAttrScaleTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentAttrScaleTable(try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentAttrScaleConfig(attr_scale_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentAttrScaleConfig(attr_scale_id, try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentSuitPublicTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentSuitPublicTable(try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentSuitPublicConfig(suit_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentSuitPublicConfig(suit_id, try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentSuitClientTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentSuitClientTable(try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentSuitClientConfig(suit_tid, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentSuitClientConfig(suit_tid, try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentBackstoryTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentBackstoryTable(try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantDisplayData(enchant_id, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantDisplayData(enchant_id, try) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantEffectDesc(enchant_id, level)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantEffectDesc(enchant_id, level) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantLevelMax(upgrade_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and 0 or EquipmentData:GetMainEquipmentEnchantLevelMax(upgrade_id) or 0
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantLevelMaxByEnchantID(enchant_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and 0 or EquipmentData:GetMainEquipmentEnchantLevelMaxByEnchantID(enchant_id) or 0
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantLevelFactor(upgrade_id, level)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantLevelFactor(upgrade_id, level) or nil
end
function SM_Common_PlayerDetailData:IsMainEquipmentEnchantLevelMax(enchant_id, level)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:IsMainEquipmentEnchantLevelMax(enchant_id, level) or false
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantEffect(enchant_id, level)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantEffect(enchant_id, level) or nil
end
function SM_Common_PlayerDetailData:GetEquipmentEnchantOccupiedCount(equipment_uid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and 0 or EquipmentData:GetEquipmentEnchantOccupiedCount(equipment_uid) or 0
end
function SM_Common_PlayerDetailData:IsEquipmentEnchantFull(equipment_uid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:IsEquipmentEnchantFull(equipment_uid) or false
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantBackstory(enchant_id, equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantBackstory(enchant_id, equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetEquipmentSlotTable(try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentSlotTable(try) or nil
end
function SM_Common_PlayerDetailData:GetEquipmentSlotConfig(slot, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentSlotConfig(slot, try) or nil
end
function SM_Common_PlayerDetailData:GetEquipmentLevel(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentLevel(equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetEquipmentSlotID(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentSlotID(equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentAffixID(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentAffixID(equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentAffixDesc(equipment_tid, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentAffixDesc(equipment_tid, try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentSuitEffectDesc(suit_tid, index, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentSuitEffectDesc(suit_tid, index, try) or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentSuitID(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentSuitID(equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetSuitEquipmentIDList(suit_tid, out_equipment_tid_list, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = out_equipment_tid_list or {}
  else
    _v0 = EquipmentData:GetSuitEquipmentIDList(suit_tid, out_equipment_tid_list, try) or out_equipment_tid_list or {}
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetSubEquipmentAttributeGroupConfig(equipment_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentAttributeGroupConfig(equipment_tid) or nil
end
function SM_Common_PlayerDetailData:GetConstNumber(key)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetConstNumber(key) or nil
end
function SM_Common_PlayerDetailData:GetEquipmentSlotMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentSlotMax() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentSlot()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentSlot() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineCostCountMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineCostCountMax() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineCostItemID()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineCostItemID() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineCostMoneyType()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineCostMoneyType() or _SP.DataManager.DataEnumTypeConfig.MoneyType.Coins
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineCostMoneyCount()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineCostMoneyCount() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineLevelMin()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and 0 or EquipmentData:GetMainEquipmentRefineLevelMin() or 0
end
function SM_Common_PlayerDetailData:GetMainEquipmentRefineLevelMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentRefineLevelMax() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantCostItemID()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantCostItemID() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantCostItemCount()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantCostItemCount() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantRecycleRate()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantRecycleRate() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantSubsistenceAllowance()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantSubsistenceAllowance() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantSlotCountMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantSlotCountMax() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantCostMoneyType()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantCostMoneyType() or _SP.DataManager.DataEnumTypeConfig.MoneyType.Coins
end
function SM_Common_PlayerDetailData:GetMainEquipmentEnchantCostMoneyCount()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentEnchantCostMoneyCount() or nil
end
function SM_Common_PlayerDetailData:GetMainEquipmentDecomposeItemID()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainEquipmentDecomposeItemID() or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentDecomposeItemID()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentDecomposeItemID() or nil
end
function SM_Common_PlayerDetailData:GetMainAttributeCountMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetMainAttributeCountMax() or nil
end
function SM_Common_PlayerDetailData:GetSubAttributeCountMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubAttributeCountMax() or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentRefineCostCountMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentRefineCostCountMax() or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentRefineCostItemID()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentRefineCostItemID() or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentRefineCostMoneyType()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentRefineCostMoneyType() or _SP.DataManager.DataEnumTypeConfig.MoneyType.Coins
end
function SM_Common_PlayerDetailData:GetSubEquipmentRefineCostMoneyCount()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentRefineCostMoneyCount() or nil
end
function SM_Common_PlayerDetailData:GetSubEquipmentRefineLevelMax()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSubEquipmentRefineLevelMax() or nil
end
function SM_Common_PlayerDetailData:GetEquipmentData(equipment_uid, try)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentData(equipment_uid, try) or nil
end
function SM_Common_PlayerDetailData:CreatePreviewEquipmentData(equip_tid, opts)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:CreatePreviewEquipmentData(equip_tid, opts) or nil
end
function SM_Common_PlayerDetailData:CreatePreviewEquipmentDataByItemID(item_tid, opts)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:CreatePreviewEquipmentDataByItemID(item_tid, opts) or nil
end
function SM_Common_PlayerDetailData:HasEquipmentData(equipment_uid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:HasEquipmentData(equipment_uid)
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetEquipmentDataList(out_equipment_data_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = out_equipment_data_list or {}
  else
    _v0 = EquipmentData:GetEquipmentDataList(out_equipment_data_list) or out_equipment_data_list or {}
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetEquipmentItemData(equipment_uid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentItemData(equipment_uid) or nil
end
function SM_Common_PlayerDetailData:GetAllEquipmentItemDataMap()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetAllEquipmentItemDataMap() or nil
end
function SM_Common_PlayerDetailData:GetAllEquipmentItemDataList(out_equipment_item_data_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = out_equipment_item_data_list or {}
  else
    _v0 = EquipmentData:GetAllEquipmentItemDataList(out_equipment_item_data_list) or out_equipment_item_data_list or {}
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetCharacterEquipmentData(character_inst_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(character_inst_id, data_source, override_source)
  if aggregate_data == nil then
    local EquipmentData = self:GetSubModuleSystem("EquipmentData")
    return EquipmentData ~= nil and EquipmentData:GetCharacterEquipmentData(character_inst_id) or nil
  end
  return aggregate_data.equipment_data
end
function SM_Common_PlayerDetailData:GetCharacterEquipmentAttributeMap(character_inst_id, specify_attribute_map, out_attribute_map, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(character_inst_id, data_source, override_source)
  local EquipmentData, _v1
  if aggregate_data == nil then
    EquipmentData = self:GetSubModuleSystem("EquipmentData")
    _v1 = EquipmentData == nil and {} or EquipmentData:GetCharacterEquipmentAttributeMap(character_inst_id, specify_attribute_map, out_attribute_map) or {}
    return _v1
  end
  if aggregate_data.equipment_data == nil then
    EquipmentData = self:GetSubModuleSystem("EquipmentData")
    _v1 = EquipmentData == nil and {} or EquipmentData:GetCharacterEquipmentAttributeMap(character_inst_id, specify_attribute_map, out_attribute_map) or {}
    return _v1
  end
  local _v0 = aggregate_data.equipment_data
  return _v0:GetAttributeBriefDataMap(out_attribute_map or {}, specify_attribute_map)
end
function SM_Common_PlayerDetailData:GetCharacterEquipmentAttributeDisplayList(character_inst_id, specify_attribute_map, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(character_inst_id, data_source, override_source)
  local EquipmentData, _v0
  if aggregate_data == nil then
    EquipmentData = self:GetSubModuleSystem("EquipmentData")
    _v0 = EquipmentData == nil and {} or EquipmentData:GetCharacterEquipmentAttributeDisplayList(character_inst_id, specify_attribute_map) or {}
    return _v0
  end
  if aggregate_data.equipment_data == nil then
    EquipmentData = self:GetSubModuleSystem("EquipmentData")
    _v0 = EquipmentData == nil and {} or EquipmentData:GetCharacterEquipmentAttributeDisplayList(character_inst_id, specify_attribute_map) or {}
    return _v0
  end
  local attribute_data_map = self:BorrowTempTable()
  aggregate_data.equipment_data:GetAttributeDataMap(aggregate_data.attribute_data_map, attribute_data_map, specify_attribute_map)
  if specify_attribute_map ~= nil then
    for attr_enum in pairs(specify_attribute_map) do
      if attribute_data_map[attr_enum] == nil then
        attribute_data_map[attr_enum] = self.OutsideAttribute.Utility:BuildAttributeData(attr_enum)
      end
    end
  end
  local display_data_list = self.OutsideAttribute.Utility:BuildAttributeDisplayDataList(attribute_data_map, _SP.DataManager.DataEnumTypeConfig.OutsideAttributeDisplayEntry.CharacterEquipment)
  for _k0, display_data in pairs(display_data_list) do
    display_data.Value = display_data.ExtraValue or display_data.BaseValue
  end
  self:ReturnTempTable(attribute_data_map)
  return display_data_list
end
function SM_Common_PlayerDetailData:GetEquipmentSuitDisplayData(suit_tid)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentSuitDisplayData(suit_tid) or nil
end
function SM_Common_PlayerDetailData:GetCharacterEquipmentSuitDisplayDataSorter(left, right)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData.CharacterEquipmentSuitDisplayDataSorter or nil
end
function SM_Common_PlayerDetailData:GetCharacterEquipmentSuitDisplayDataList(character_inst_id, out_data_list, active_only, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(character_inst_id, data_source, override_source)
  local EquipmentData_2, _v0
  if aggregate_data == nil then
    EquipmentData_2 = self:GetSubModuleSystem("EquipmentData")
    if EquipmentData_2 == nil then
      _v0 = out_data_list or {}
    else
      _v0 = EquipmentData_2:GetCharacterEquipmentSuitDisplayDataList(character_inst_id, out_data_list, active_only) or out_data_list or {}
    end
    return _v0
  end
  if aggregate_data.equipment_data == nil then
    EquipmentData_2 = self:GetSubModuleSystem("EquipmentData")
    if EquipmentData_2 == nil then
      _v0 = out_data_list or {}
    else
      _v0 = EquipmentData_2:GetCharacterEquipmentSuitDisplayDataList(character_inst_id, out_data_list, active_only) or out_data_list or {}
    end
    return _v0
  end
  if not out_data_list then
    out_data_list = {}
  end
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  for _k0, suit_data in ipairs(aggregate_data.equipment_data.SuitList) do
    local display_data
    if active_only then
      if suit_data:IsActive() then
        display_data = EquipmentData ~= nil and EquipmentData:GetEquipmentSuitDisplayData(suit_data.TID) or nil
        if display_data ~= nil then
          for index = 1, #display_data.effect_list do
            display_data.effect_list[index].is_active = suit_data:IsActive(index)
          end
          out_data_list[#out_data_list + 1] = display_data
        end
      end
    else
      display_data = EquipmentData ~= nil and EquipmentData:GetEquipmentSuitDisplayData(suit_data.TID) or nil
      if display_data ~= nil then
        for index = 1, #display_data.effect_list do
          display_data.effect_list[index].is_active = suit_data:IsActive(index)
        end
        out_data_list[#out_data_list + 1] = display_data
      end
    end
  end
  table.sort(out_data_list, EquipmentData.CharacterEquipmentSuitDisplayDataSorter)
  return out_data_list
end
function SM_Common_PlayerDetailData:CollectCharacterEquipmentSuitAffixIDList(character_inst_id, out_affix_id_list, active_only, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(character_inst_id, data_source, override_source)
  local EquipmentData, _v1
  if aggregate_data == nil then
    EquipmentData = self:GetSubModuleSystem("EquipmentData")
    if EquipmentData == nil then
      _v1 = out_affix_id_list or {}
    else
      _v1 = EquipmentData:CollectCharacterEquipmentSuitAffixIDList(character_inst_id, out_affix_id_list, active_only) or out_affix_id_list or {}
    end
    return _v1
  end
  if aggregate_data.equipment_data == nil then
    EquipmentData = self:GetSubModuleSystem("EquipmentData")
    if EquipmentData == nil then
      _v1 = out_affix_id_list or {}
    else
      _v1 = EquipmentData:CollectCharacterEquipmentSuitAffixIDList(character_inst_id, out_affix_id_list, active_only) or out_affix_id_list or {}
    end
    return _v1
  end
  local _v0 = aggregate_data.equipment_data
  return _v0:CollectSuitAffixID(out_affix_id_list or {}, active_only)
end
function SM_Common_PlayerDetailData:IsMainEquipmentRefineFunctionUnlocked()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:IsMainEquipmentRefineFunctionUnlocked()
  end
  return _v0
end
function SM_Common_PlayerDetailData:IsSubEquipmentRefineFunctionUnlocked()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:IsSubEquipmentRefineFunctionUnlocked()
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetEquipmentAutoMatchRefineMaterial(equipment_uid, out_cost_equipment_data_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetEquipmentAutoMatchRefineMaterial(equipment_uid, out_cost_equipment_data_list) or nil
end
function SM_Common_PlayerDetailData:IsMainEquipmentEnchantFunctionUnlocked()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local _v0
  if EquipmentData == nil then
    _v0 = false
  else
    _v0 = EquipmentData:IsMainEquipmentEnchantFunctionUnlocked()
  end
  return _v0
end
function SM_Common_PlayerDetailData:GetEquipmentDecomposePreview(equipment_data_list, out_item_id_count_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData == nil then
    return out_item_id_count_list or {}, 0
  end
  local item_id_count_list, money_count = EquipmentData:GetDecomposePreview(equipment_data_list, out_item_id_count_list)
  return item_id_count_list, money_count
end
function SM_Common_PlayerDetailData:GetEquipmentFilterContext()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetFilterContext() or nil
end
function SM_Common_PlayerDetailData:SetEquipmentFilterContext(filter_context)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:SetFilterContext(filter_context)
  end
end
function SM_Common_PlayerDetailData:GetEquipmentFilterFunction()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData == nil then
    return
  end
  return EquipmentData.FilterFunction
end
function SM_Common_PlayerDetailData:FilterEquipmentData(filter_context, in_equipment_data_list, out_equipment_data_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:FilterEquipmentData(filter_context, in_equipment_data_list, out_equipment_data_list) or in_equipment_data_list
end
function SM_Common_PlayerDetailData:GetEquipmentSorterContext()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData ~= nil and EquipmentData:GetSorterContext() or nil
end
function SM_Common_PlayerDetailData:SetEquipmentSorterContext(sorter_context)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:SetSorterContext(sorter_context)
  end
end
function SM_Common_PlayerDetailData:GetEquipmentSorterFunction()
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData == nil then
    return
  end
  return EquipmentData.SorterFunction
end
function SM_Common_PlayerDetailData:SortEquipmentData(sorter_context, equipment_data_list)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:SortEquipmentData(sorter_context, equipment_data_list)
  end
end
function SM_Common_PlayerDetailData:CollectCharacterEquipmentAffixIDList(character_inst_id, out_affix_id_list, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(character_inst_id, data_source, override_source)
  local EquipmentData_2, _v0
  if aggregate_data == nil then
    EquipmentData_2 = self:GetSubModuleSystem("EquipmentData")
    if EquipmentData_2 == nil then
      _v0 = out_affix_id_list or {}
    else
      _v0 = EquipmentData_2:CollectCharacterEquipmentAffixIDList(character_inst_id, out_affix_id_list) or out_affix_id_list or {}
    end
    return _v0
  end
  if aggregate_data.equipment_data == nil then
    EquipmentData_2 = self:GetSubModuleSystem("EquipmentData")
    if EquipmentData_2 == nil then
      _v0 = out_affix_id_list or {}
    else
      _v0 = EquipmentData_2:CollectCharacterEquipmentAffixIDList(character_inst_id, out_affix_id_list) or out_affix_id_list or {}
    end
    return _v0
  end
  if not out_affix_id_list then
    out_affix_id_list = {}
  end
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  local main_slot = EquipmentData ~= nil and EquipmentData:GetMainEquipmentSlot() or nil
  local main_equipment = main_slot ~= nil and aggregate_data.equipment_data:GetEquipmentInSlot(main_slot) or nil
  if main_equipment ~= nil then
    if main_equipment.AffixID ~= nil then
      if 0 < main_equipment.AffixID then
        if _SP.FindValueKeyInTbl(out_affix_id_list, main_equipment.AffixID) == nil then
          out_affix_id_list[#out_affix_id_list + 1] = main_equipment.AffixID
        end
      end
    end
  end
  return aggregate_data.equipment_data:CollectSuitAffixID(out_affix_id_list, true)
end
function SM_Common_PlayerDetailData:RegisterEquipmentAddDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterAddDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentAddDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterAddDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentDataChangedDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterEquipmentDataChangedDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentDataChangedDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterEquipmentDataChangedDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentRemoveDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterRemoveDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentRemoveDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterRemoveDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentItemDataAddDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterEquipmentItemDataAddDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentItemDataAddDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterEquipmentItemDataAddDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentItemDataRemoveDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterEquipmentItemDataRemoveDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentItemDataRemoveDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterEquipmentItemDataRemoveDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentWearDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterWearDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentWearDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterWearDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentUnWearDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterUnWearDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentUnWearDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterUnWearDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentLockDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterLockDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentLockDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterLockDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentRefineDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterRefineDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentRefineDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterRefineDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentEnchantDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterEnchantDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentEnchantDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterEnchantDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterEquipmentEnchantConfirmDelegate(lua_object, callback, ...)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  return EquipmentData == nil and -1 or EquipmentData:RegisterEnchantConfirmDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterEquipmentEnchantConfirmDelegate(bind_id)
  local EquipmentData = self:GetSubModuleSystem("EquipmentData")
  if EquipmentData ~= nil then
    EquipmentData:UnRegisterEnchantConfirmDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterCharacterConstellationActive(luaObject, luaCallback, ...)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    return ConstellationData:RegisterCharacterConstellationActive(luaObject, luaCallback, ...)
  end
end
function SM_Common_PlayerDetailData:UnRegisterCharacterConstellationActive(bindID)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    ConstellationData:UnRegisterCharacterConstellationActive(bindID)
  end
end
function SM_Common_PlayerDetailData:RegisterConstellationDataChangedDelegate(lua_object, callback, ...)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  return ConstellationData == nil and -1 or ConstellationData:RegisterConstellationDataChangedDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterConstellationDataChangedDelegate(bind_id)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData ~= nil then
    ConstellationData:UnRegisterConstellationDataChangedDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:GetCharacterConstellationDisplayInfo(character_id)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    return ConstellationData:GetCharacterConstellationDisplayInfo(character_id)
  end
end
function SM_Common_PlayerDetailData:GetCharacterConstellationLevel(inst_id, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local ConstellationData
  if aggregate_data == nil then
    ConstellationData = self:GetSubModuleSystem("ConstellationData")
    if ConstellationData then
      return ConstellationData:GetCharacterConstellationLevel(inst_id)
    end
    return
  end
  if aggregate_data.constellation_data == nil then
    ConstellationData = self:GetSubModuleSystem("ConstellationData")
    if ConstellationData then
      return ConstellationData:GetCharacterConstellationLevel(inst_id)
    end
    return
  end
  return aggregate_data.constellation_data.level
end
function SM_Common_PlayerDetailData:GetCharacterConstellationLevelByCharacterID(character_id, data_source, override_source)
  return self:GetCharacterConstellationLevel(self:GetInstIDByCharacterID(character_id, data_source, true), data_source, override_source)
end
function SM_Common_PlayerDetailData:GetAffixesFromConstellation(inst_id_list, data_source, override_source, out_affix_map)
  local result = out_affix_map or {}
  local formal_inst_id_list = self:BorrowTempTable()
  for _k0, inst_id in pairs(inst_id_list or {}) do
    local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
    local debug_affix_id_list
    if aggregate_data == nil then
      debug_affix_id_list = self.AutoFightTeam ~= nil and self.AutoFightTeam:GetDebugConstellationAffixes(inst_id) or nil
      if debug_affix_id_list == nil then
        formal_inst_id_list[#formal_inst_id_list + 1] = inst_id
      else
        result[inst_id] = _SP.CopyTable(debug_affix_id_list, {})
        _SP.Logger.LogWithGFrameNumber("[CharacterTmpTeamDebug] ConstellationAffixesProvided InstID=%s AffixCount=%s Source=AutoFightTeamDebugCache", tostring(inst_id), tostring(#debug_affix_id_list))
      end
    elseif aggregate_data.constellation_data == nil then
      debug_affix_id_list = self.AutoFightTeam ~= nil and self.AutoFightTeam:GetDebugConstellationAffixes(inst_id) or nil
      if debug_affix_id_list == nil then
        formal_inst_id_list[#formal_inst_id_list + 1] = inst_id
      else
        result[inst_id] = _SP.CopyTable(debug_affix_id_list, {})
        _SP.Logger.LogWithGFrameNumber("[CharacterTmpTeamDebug] ConstellationAffixesProvided InstID=%s AffixCount=%s Source=AutoFightTeamDebugCache", tostring(inst_id), tostring(#debug_affix_id_list))
      end
    else
      result[inst_id] = _SP.CopyTable(aggregate_data.constellation_data.affix_id_list, {})
    end
  end
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  local formal_result = ConstellationData ~= nil and ConstellationData:GetAffixesFromConstellation(formal_inst_id_list) or nil
  for inst_id_2, affix_id_list in pairs(formal_result or {}) do
    result[inst_id_2] = affix_id_list
  end
  self:ReturnTempTable(formal_inst_id_list)
  return result
end
function SM_Common_PlayerDetailData:GetSkillExtraLevelFromConstellation(inst_id, out_skill_type_level_map, data_source, override_source)
  if not out_skill_type_level_map then
    out_skill_type_level_map = {}
  end
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local ConstellationData
  if aggregate_data == nil then
    ConstellationData = self:GetSubModuleSystem("ConstellationData")
    if ConstellationData ~= nil then
      ConstellationData:GetSkillExtraLevelFromConstellation(inst_id, out_skill_type_level_map)
    end
    return out_skill_type_level_map
  end
  if aggregate_data.constellation_data == nil then
    ConstellationData = self:GetSubModuleSystem("ConstellationData")
    if ConstellationData ~= nil then
      ConstellationData:GetSkillExtraLevelFromConstellation(inst_id, out_skill_type_level_map)
    end
    return out_skill_type_level_map
  end
  for skill_type, extra_level in pairs(aggregate_data.constellation_data.skill_extra_level_map) do
    out_skill_type_level_map[skill_type] = (out_skill_type_level_map[skill_type] or 0) + extra_level
  end
  return out_skill_type_level_map
end
function SM_Common_PlayerDetailData:GetMaxConstellationLevel()
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    return ConstellationData:GetMaxConstellationLevel()
  end
end
function SM_Common_PlayerDetailData:GetConstellationState(inst_id, point, data_source, override_source)
  local aggregate_data = self:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  local ConstellationData
  if aggregate_data == nil then
    ConstellationData = self:GetSubModuleSystem("ConstellationData")
    if ConstellationData then
      return ConstellationData:GetConstellationState(inst_id, point)
    end
    return UE.EConstellationState.Deactivated
  end
  if aggregate_data.constellation_data == nil then
    ConstellationData = self:GetSubModuleSystem("ConstellationData")
    if ConstellationData then
      return ConstellationData:GetConstellationState(inst_id, point)
    end
    return UE.EConstellationState.Deactivated
  end
  return point <= aggregate_data.constellation_data.level and UE.EConstellationState.Activated or UE.EConstellationState.Deactivated
end
function SM_Common_PlayerDetailData:GetActiveConstellationAudioInfo(character_id, point)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    local voiceID, voiceWeight = ConstellationData:GetActiveConstellationAudioInfo(character_id, point)
    return voiceID, voiceWeight
  end
  return nil, nil
end
function SM_Common_PlayerDetailData:IsActiveConstellationCostEnough(character_id)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    return ConstellationData:IsActiveConstellationCostEnough(character_id)
  end
end
function SM_Common_PlayerDetailData:GetActiveConstellationCostInfo(character_id)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    return ConstellationData:GetActiveConstellationCostInfo(character_id)
  end
  return nil
end
function SM_Common_PlayerDetailData:Request_ActiveConstellation(inst_id, point)
  local ConstellationData = self:GetSubModuleSystem("ConstellationData")
  if ConstellationData then
    ConstellationData:Request_ActiveConstellation(inst_id, point)
  end
end
function SM_Common_PlayerDetailData:ResolveCharacterOverrideData(inst_id, data_source, override_source)
  if self.OverrideDataSystem == nil then
    return nil
  end
  local source_enum = _SP.DataManager.DataEnumTypeConfig.CharacterOverrideSource
  if data_source == nil then
    if override_source == source_enum.None then
      return nil
    end
    return self.OverrideDataSystem:GetCharacterOverrideData(inst_id, override_source)
  end
  if data_source == self.CharacterDataSource.Override then
    if override_source == source_enum.None then
      return nil
    end
    return self.OverrideDataSystem:GetCharacterOverrideData(inst_id, override_source)
  end
  return nil
end
function SM_Common_PlayerDetailData:StartCharacterOverride(inst_id, source, override_id, options)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:StartCharacterOverride(inst_id, source, override_id, options) or false
end
function SM_Common_PlayerDetailData:StartCurrentTeamOverride(source, override_id, options)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:StartCurrentTeamOverride(source, override_id, options) or false
end
function SM_Common_PlayerDetailData:StopCharacterOverride(inst_id, source)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:StopCharacterOverride(inst_id, source) or false
end
function SM_Common_PlayerDetailData:StopCurrentTeamOverride(source)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:StopCurrentTeamOverride(source) or false
end
function SM_Common_PlayerDetailData:IsCharacterCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterLevelCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterLevelCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterTalentCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterTalentCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterConstellationCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterConstellationCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterMotiveIDCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterMotiveIDCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterMotiveTrainingCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterMotiveTrainingCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterMainEquipmentCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterMainEquipmentCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterSubEquipmentCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterSubEquipmentCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterHPCanBeOverride(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterHPCanBeOverride(inst_id, override_id) or false
end
function SM_Common_PlayerDetailData:IsCharacterOverridden(inst_id, source)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:IsCharacterOverridden(inst_id, source) or false
end
function SM_Common_PlayerDetailData:GetCharacterCurrentOverride(inst_id)
  if self.OverrideDataSystem == nil then
    return _SP.DataManager.DataEnumTypeConfig.CharacterOverrideSource.None, 0
  end
  return self.OverrideDataSystem:GetCharacterCurrentOverride(inst_id)
end
function SM_Common_PlayerDetailData:GetCharacterOverridePreviewData(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:GetCharacterOverridePreviewData(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:GetCharacterOverridePreviewDataByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:GetCharacterOverridePreviewDataByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideLevel(character_id, override_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideLevel(character_id, override_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideBreakLevel(character_id, override_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideBreakLevel(character_id, override_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideLevelAttributeDataMap(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideLevelAttributeDataMap(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideTalentData(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideTalentData(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideTalentNodeLevel(character_id, override_id, node_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideTalentNodeLevel(character_id, override_id, node_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideTalentAttributeDataMap(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideTalentAttributeDataMap(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideConstellationData(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideConstellationData(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideConstellationLevel(character_id, override_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideConstellationLevel(character_id, override_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideConstellationAttributeDataMap(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideConstellationAttributeDataMap(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideMotiveData(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideMotiveData(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideMotiveAttributeDataMap(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideMotiveAttributeDataMap(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideEquipmentData(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideEquipmentData(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideEquipmentInSlot(character_id, override_id, slot)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideEquipmentInSlot(character_id, override_id, slot) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideEquipmentAttributeDataMap(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideEquipmentAttributeDataMap(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideAttributeDataMap(character_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideAttributeDataMap(character_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideAttributeValue(character_id, override_id, attr_enum)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideAttributeValue(character_id, override_id, attr_enum) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideLevelByInstID(inst_id, override_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideLevelByInstID(inst_id, override_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideBreakLevelByInstID(inst_id, override_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideBreakLevelByInstID(inst_id, override_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideLevelAttributeDataMapByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideLevelAttributeDataMapByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideTalentDataByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideTalentDataByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideTalentNodeLevelByInstID(inst_id, override_id, node_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideTalentNodeLevelByInstID(inst_id, override_id, node_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideTalentAttributeDataMapByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideTalentAttributeDataMapByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideConstellationDataByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideConstellationDataByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideConstellationLevelByInstID(inst_id, override_id)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideConstellationLevelByInstID(inst_id, override_id) or 0
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideConstellationAttributeDataMapByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideConstellationAttributeDataMapByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideMotiveDataByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideMotiveDataByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideMotiveAttributeDataMapByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideMotiveAttributeDataMapByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideEquipmentDataByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideEquipmentDataByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideEquipmentInSlotByInstID(inst_id, override_id, slot)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideEquipmentInSlotByInstID(inst_id, override_id, slot) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideEquipmentAttributeDataMapByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideEquipmentAttributeDataMapByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideAttributeDataMapByInstID(inst_id, override_id)
  return self.OverrideDataSystem ~= nil and self.OverrideDataSystem:PreviewCharacterOverrideAttributeDataMapByInstID(inst_id, override_id) or nil
end
function SM_Common_PlayerDetailData:PreviewCharacterOverrideAttributeValueByInstID(inst_id, override_id, attr_enum)
  return self.OverrideDataSystem == nil and 0 or self.OverrideDataSystem:PreviewCharacterOverrideAttributeValueByInstID(inst_id, override_id, attr_enum) or 0
end
function SM_Common_PlayerDetailData:RegisterCharacterOverrideSourceDelegate(lua_object, callback, ...)
  return self.OverrideDataSystem == nil and -1 or self.OverrideDataSystem:RegisterCharacterOverrideSourceDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterCharacterOverrideSourceDelegate(bind_id)
  if self.OverrideDataSystem ~= nil then
    self.OverrideDataSystem:UnRegisterCharacterOverrideSourceDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:RegisterCharacterOverrideApplyDelegate(lua_object, callback, ...)
  return self.OverrideDataSystem == nil and -1 or self.OverrideDataSystem:RegisterCharacterOverrideApplyDelegate(lua_object, callback, ...) or -1
end
function SM_Common_PlayerDetailData:UnRegisterCharacterOverrideApplyDelegate(bind_id)
  if self.OverrideDataSystem ~= nil then
    self.OverrideDataSystem:UnRegisterCharacterOverrideApplyDelegate(bind_id)
  end
end
function SM_Common_PlayerDetailData:Request_ChangeGuideBookGuidingCharacter(character_id, local_resp)
  self.GuideBookData:Request_ChangeGuidingCharacter(character_id, local_resp)
end
function SM_Common_PlayerDetailData:Request_ChangeGuideBookMaterialSwitchState(state, local_resp)
  self.GuideBookData:Request_ChangeMaterialSwitchState(state, local_resp)
end
function SM_Common_PlayerDetailData:GetGuideBookGuidingCharacterID()
  return self.GuideBookData:GetGuidingCharacterID()
end
function SM_Common_PlayerDetailData:GetGuideBookMaterialSwitchState()
  return self.GuideBookData:GetMaterialSwitchState()
end
function SM_Common_PlayerDetailData:GetGuideBookMaterialSourceData(source_id)
  return self.GuideBookData:GetGuideBookMaterialSourceData(source_id)
end
function SM_Common_PlayerDetailData:IsGuideBookMaterialSourceReachable(source_id, out_reachable_data)
  return self.GuideBookData:IsGuideBookMaterialSourceReachable(source_id, out_reachable_data)
end
function SM_Common_PlayerDetailData:GotoGuideBookMaterialSource(source_id)
  return self.GuideBookData:GotoGuideBookMaterialSource(source_id)
end
function SM_Common_PlayerDetailData:GetCharacterMotiveGuideData(character_id)
  return self.GuideBookData:GetCharacterMotiveGuideData(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterEquipmentGuideData(character_id)
  return self.GuideBookData:GetCharacterEquipmentGuideData(character_id)
end
function SM_Common_PlayerDetailData:GetCharacterTeamGuidePlanList(main_character_id)
  return self.GuideBookData:GetCharacterTeamGuidePlanList(main_character_id)
end
function SM_Common_PlayerDetailData:GetCharacterGuideBookMaterialRequirement(character_id, insufficient_only, use_max_world_level, out_material_data_by_group)
  return self.GuideBookData:GetCharacterGuideBookMaterialRequirement(character_id, insufficient_only, use_max_world_level, out_material_data_by_group)
end
function SM_Common_PlayerDetailData:GetCharacterGuideBookMaterialSource(character_id, insufficient_only, use_max_world_level, out_source_data_by_group)
  return self.GuideBookData:GetCharacterGuideBookMaterialSource(character_id, insufficient_only, use_max_world_level, out_source_data_by_group)
end
function SM_Common_PlayerDetailData:RegisterGuideBookGuidingCharacterChangedDelegate(lua_object, callback, ...)
  return self.GuideBookData:RegisterGuidingCharacterChangedDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterGuideBookGuidingCharacterChangedDelegate(bind_id)
  self.GuideBookData:UnRegisterGuidingCharacterChangedDelegate(bind_id)
end
function SM_Common_PlayerDetailData:RegisterGuideBookMaterialSwitchStateChangedDelegate(lua_object, callback, ...)
  return self.GuideBookData:RegisterMaterialSwitchStateChangedDelegate(lua_object, callback, ...)
end
function SM_Common_PlayerDetailData:UnRegisterGuideBookMaterialSwitchStateChangedDelegate(bind_id)
  self.GuideBookData:UnRegisterMaterialSwitchStateChangedDelegate(bind_id)
end
function SM_Common_PlayerDetailData:BorrowTempTable(no_log)
  if self.TempTablePool == nil then
    self.TempTablePool = require("Util/BusinessUtil/TempTablePool").New("PlayerDetailData")
  end
  local _v0 = self.TempTablePool
  return _v0:BorrowTempTable(not self:GetEnableDebug() and true or no_log)
end
function SM_Common_PlayerDetailData:ReturnTempTable(temp_table, no_log)
  if self.TempTablePool == nil then
    return
  end
  local _v0 = self.TempTablePool
  _v0:ReturnTempTable(temp_table, not self:GetEnableDebug() and true or no_log)
end
function SM_Common_PlayerDetailData:RecursiveReturnTempTable(temp_table, no_log)
  if self.TempTablePool == nil then
    return
  end
  local _v0 = self.TempTablePool
  _v0:RecursiveReturnTempTable(temp_table, not self:GetEnableDebug() and true or no_log)
end
function SM_Common_PlayerDetailData:OnProtocolErrorCode(error_text, error_code)
  _SP.Logger.LogError("%s: %s", type(error_text) == "string" and error_text or "OnProtocolErrorCode", _SP.NetWork:GetErrorMessage(error_code))
  local PopupModule = self:GetOtherSubModule("Popup")
  if PopupModule ~= nil then
    PopupModule:ShowErrorCodeToast(error_code)
  end
end
function SM_Common_PlayerDetailData:SendRequestCurTeamData()
  local TeamData = self:GetSubModuleSystem("TeamData")
  TeamData:SendRequestCurTeamData()
end
return SM_Common_PlayerDetailData