local s_CSM_TCS_TaskChangeSkin = _SP.MakeClass(_SP.CommonDefine.LuaFilePath.SubModuleSystemBase)
function s_CSM_TCS_TaskChangeSkin:OnConstruct()
  local taskSubModule = self:GetOtherSubModule("GameTaskSystem")
  if taskSubModule ~= nil then
    self.TaskInfoSystem = taskSubModule:GetSubModuleSystem("TaskInfoSystem")
    if self.TaskInfoSystem ~= nil then
      self.Handler_Create = self.TaskInfoSystem.MultiCastDelegate_OnTaskPersistentCreate:Register(self, self.ProcessEventStart)
      self.Handler_Destroy = self.TaskInfoSystem.MultiCastDelegate_OnTaskPersistentDestroy:Register(self, self.ProcessEventEnd)
    end
  end
  self.GameplaySysDisp = self:GetOtherSubModule("GameplaySystemDispatcher")
  if self.GameplaySysDisp ~= nil then
    self.GameplaySysHandle = self.GameplaySysDisp:RequestSystemPipeline(_SP.SystemFunctionController.Config.SystemFunctionType.SFT_TaskChangeSkin)
    self.GameplaySysHandle:RegistSystemActivePrepare(self, self.OnGameSystemActivePrepare)
    self.GameplaySysHandle:RegistSystemActiveStart(self, self.OnGameSystemActiveStart)
    self.GameplaySysHandle:RegistSystemDeActiveStart(self, self.OnGameSystemDeActiveStart)
  end
  self.RoleManagerSubModule = self:GetOtherSubModule("RoleManager")
  self.PDDModule = self:GetOtherSubModule("PlayerDetailDataModule")
  if self.PDDModule ~= nil then
    self.Handler_TeamChange = self.PDDModule:RegisterOnTmpTeamCharacterChange(self, self.OnTempTeamChange)
  end
  self.SystemType = _SP.DataManager.DataEnumTypeConfig.ETaskObjectSystemType
  self.ChangeSkinFlag = false
  self.Handle_ChangeSkin = _SP.CppEventCenter:RegisterCppEvent(UE.ESPGameLuaEvent.OnHeroSkinChanged, self, self.CPPCallBack_HeroSkinChanged)
  self.Handle_ChangeSkinFailed = _SP.CppEventCenter:RegisterCppEvent(UE.ESPGameLuaEvent.OnHeroSkinChangeFailed, self, self.CPPCallBack_HeroSkinChangeFailed)
end
function s_CSM_TCS_TaskChangeSkin:OnInitialize()
  self.TaskChangeSkinRecord = nil
  self.ChangeSkinTimer = 3
  self.ChangeSkinTimer_handler = _SP.DeclarationUtil.LuaTimerEvent()
  self.ChangeSkinTimer_handler:Bind(self, self.ChangeSkinTimeoutReset)
end
function s_CSM_TCS_TaskChangeSkin:OnCoreTick(DeltaTime)
  self.ChangeSkinTimer_handler:TickEvent(DeltaTime)
end
function s_CSM_TCS_TaskChangeSkin:OnUnInitialize()
  if self.Handler_TeamChange ~= nil then
    if self.PDDModule ~= nil then
      self.PDDModule:UnRegisterOnTmpTeamCharacterChange(self.Handler_TeamChange)
      self.PDDModule = nil
    end
    self.Handler_TeamChange = nil
  end
  if self.GameplaySysDisp ~= nil then
    self.GameplaySysDisp:ReleaseSystemPipeline(_SP.SystemFunctionController.Config.SystemFunctionType.SFT_TaskChangeSkin)
    self.GameplaySysHandle = nil
    self.GameplaySysDisp = nil
  end
  if self.TaskInfoSystem ~= nil then
    if self.Handler_Create ~= nil then
      self.TaskInfoSystem.MultiCastDelegate_OnTaskPersistentCreate:UnRegister(self.Handler_Create)
      self.Handler_Create = nil
    end
  end
  if self.TaskInfoSystem ~= nil then
    if self.Handler_Destroy ~= nil then
      self.TaskInfoSystem.MultiCastDelegate_OnTaskPersistentDestroy:UnRegister(self.Handler_Destroy)
      self.Handler_Destroy = nil
    end
  end
  if self.Handle_ChangeSkin ~= nil then
    _SP.CppEventCenter:UnRegisterCppEvent(self.Handle_ChangeSkin)
    self.Handle_ChangeSkin = nil
  end
  if self.Handle_ChangeSkinFailed ~= nil then
    _SP.CppEventCenter:UnRegisterCppEvent(self.Handle_ChangeSkinFailed)
    self.Handle_ChangeSkinFailed = nil
  end
  self.TaskInfoSystem = nil
end
function s_CSM_TCS_TaskChangeSkin:ProcessEventStart(ConfigData)
  local WorldRegionModule = self:GetOtherSubModule("WorldRegionModule")
  if WorldRegionModule == nil then
    return
  end
  if WorldRegionModule:GetWorldID() == ConfigData.MapID then
    if ConfigData.SystemType == self.SystemType.TaskChangeSkin then
      local eventID = self:GetPersistentID(ConfigData)
      if self.GameplaySysDisp == nil then
        _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventStart Error", tostring(eventID))
      elseif eventID == nil then
        _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventStart Error", tostring(eventID))
      elseif self.TaskChangeSkinRecord == nil then
        if tonumber(ConfigData.ObjectParam) == nil then
          _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventStart Error", tostring(eventID))
        else
          _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventStart Skin Change Begin", tostring(eventID))
          local param = {
            EventType = self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin,
            EventID = eventID,
          }
          self.TaskChangeSkinRecord = {
            ConfigData = ConfigData,
            ChangePawnData = {},
          }
          self.GameplaySysDisp:PushRequest(_SP.SystemFunctionController.Config.SystemFunctionType.SFT_TaskChangeSkin, param)
        end
      else
        _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventStart Error", tostring(eventID))
      end
    end
    return
  end
end
function s_CSM_TCS_TaskChangeSkin:ProcessEventEnd(ConfigData, bFromUnInitialize)
  if ConfigData.SystemType == self.SystemType.TaskChangeSkin then
    local eventID = self:GetPersistentID(ConfigData)
    if self.GameplaySysDisp == nil then
      _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventEnd Error", tostring(eventID))
    elseif eventID == nil then
      _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventEnd Error", tostring(eventID))
    elseif self.TaskChangeSkinRecord == nil then
      _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventEnd Error", tostring(eventID))
    else
      _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] ProcessEventEnd Skin Change Reset", tostring(eventID))
      local param = {
        EventType = self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin_Reset,
        EventID = eventID,
      }
      self.GameplaySysDisp:PushRequest(_SP.SystemFunctionController.Config.SystemFunctionType.SFT_TaskChangeSkin, param)
    end
  end
end
function s_CSM_TCS_TaskChangeSkin:OnGameSystemActivePrepare(Params, OutActivePrepareParams)
  OutActivePrepareParams.PlayFadeIn = true
end
function s_CSM_TCS_TaskChangeSkin:OnGameSystemActiveStart(Params)
  self.ChangeSkinFlag = true
  if self.RoleManagerSubModule == nil then
    self:ExitGameSystemController()
    _SP.Logger.LogError("s_CSM_TCS_TaskChangeSkin:OnGameSystemActiveStart Fail.")
  elseif Params[1] == nil then
    self:ExitGameSystemController()
    _SP.Logger.LogError("s_CSM_TCS_TaskChangeSkin:OnGameSystemActiveStart Fail.")
  else
    local sfc_Params = Params[1]
    local eventRecord = self.TaskChangeSkinRecord
    local PlayerDetailModule = self:GetOtherSubModule("PlayerDetailDataModule")
    if PlayerDetailModule == nil then
      self:ExitGameSystemController()
    elseif eventRecord == nil then
      self:ExitGameSystemController()
    elseif eventRecord.ChangePawnData == nil then
      self:ExitGameSystemController()
    else
      local applySkinRet = false
      self.ChangeSkinTimer_handler:Start(false, self.ChangeSkinTimer)
      if sfc_Params.EventType == self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin then
        local pawnData = {
          EventType = self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin,
          PawnID = math.tointeger(PlayerDetailModule:GetCurrentMainRoleIDInTeam()),
          SkinIndex = math.tointeger(eventRecord.ConfigData.ObjectParam),
        }
        eventRecord.ChangePawnData[pawnData.PawnID] = pawnData
        applySkinRet = self.RoleManagerSubModule:ApplyCharacterSkin(pawnData.PawnID, pawnData.SkinIndex)
        if applySkinRet then
          _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] OnGameSystemActiveStart Skin Change PawnID =[%s], SkinIdx = [%s]", tostring(sfc_Params.EventID), tostring(pawnData.PawnID), tostring(pawnData.SkinIndex))
        else
          _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin OnGameSystemActiveStart Character not Find", tostring(pawnData.PawnID))
        end
      elseif sfc_Params.EventType == self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin_Reset then
        local curTeamMembers = self.PDDModule:GetCurrentTeamCharacterCIDsConst()
        for _k1, pawnData_2 in pairs(eventRecord.ChangePawnData) do
          pawnData_2.EventType = self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin_Reset
          for _k0, charID in ipairs(curTeamMembers) do
            if charID == pawnData_2.PawnID then
              local ret = self.RoleManagerSubModule:ResetCharacterSkin(pawnData_2.PawnID)
              if ret then
                applySkinRet = ret
                _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] OnGameSystemActiveStart Reset Skin PawnID =[%s], SkinIdx = [%s]", tostring(sfc_Params.EventID), tostring(pawnData_2.PawnID), tostring(pawnData_2.SkinIndex))
              else
                _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin OnGameSystemActiveStart Reset Character not Find", tostring(pawnData_2.PawnID))
              end
            end
          end
        end
      end
      if not applySkinRet then
        _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin OnGameSystemActiveStart Failed TryExit")
        self:ExitGameSystemController()
      end
    end
  end
end
function s_CSM_TCS_TaskChangeSkin:CPPCallBack_HeroSkinChanged(Param)
  local pawnID, skinIdx = self:ParseParam(Param)
  if self.TaskChangeSkinRecord ~= nil then
    if self.TaskChangeSkinRecord.ChangePawnData ~= nil then
      if self.TaskChangeSkinRecord.ChangePawnData[pawnID] ~= nil then
        local result = false
        local bBlockSpecialAction = false
        local changePawnData = self.TaskChangeSkinRecord.ChangePawnData[pawnID]
        local pawnDefaultSkin = self.RoleManagerSubModule:GetCharacterDefaultSkin(pawnID)
        if pawnDefaultSkin < 0 then
          pawnDefaultSkin = self.PDDModule.SubModuleConfig.SP_CHARACTER_DEFAULT_SKIN_ID
        end
        if skinIdx == pawnDefaultSkin then
          if changePawnData.EventType == self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin_Reset then
            result = true
          elseif changePawnData.SkinIndex == skinIdx then
            if changePawnData.EventType == self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin then
              bBlockSpecialAction = true
              result = true
            end
          end
        elseif changePawnData.SkinIndex == skinIdx then
          if changePawnData.EventType == self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin then
            bBlockSpecialAction = true
            result = true
          end
        end
        _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin:CPPCallBack_HeroSkinChanged ", tostring(pawnID), tostring(skinIdx))
        if result == true then
          if self.RoleManagerSubModule ~= nil then
            self.RoleManagerSubModule:DisableCharacterSpecialAction(bBlockSpecialAction)
          end
          _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin:CPPCallBack_HeroSkinChanged Begin Exit")
          self:ExitGameSystemController()
        end
      end
    end
  end
  _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin:CPPCallBack_HeroSkinChanged Finished")
end
function s_CSM_TCS_TaskChangeSkin:CPPCallBack_HeroSkinChangeFailed(Param)
  local pawnID, skinIdx = self:ParseParam(Param)
  _SP.Logger.LogError("s_CSM_TCS_TaskChangeSkin:HeroSkinChangeFailed ", tostring(pawnID), tostring(skinIdx))
  if self.RoleManagerSubModule ~= nil then
    self.RoleManagerSubModule:DisableCharacterSpecialAction(false)
  end
  self.TaskChangeSkinRecord = nil
  self:ExitGameSystemController()
end
function s_CSM_TCS_TaskChangeSkin:ChangeSkinTimeoutReset()
  _SP.Logger.LogError("s_CSM_TCS_TaskChangeSkin:ChangeSkinTimeoutReset")
  if self.RoleManagerSubModule ~= nil then
    self.RoleManagerSubModule:DisableCharacterSpecialAction(false)
  end
  self:ExitGameSystemController()
end
function s_CSM_TCS_TaskChangeSkin:ExitGameSystemController()
  if self.GameplaySysHandle ~= nil then
    if self.ChangeSkinFlag then
      self.GameplaySysHandle:OnSystemActiveFinished({BlinkBlackOut = true})
      self.GameplaySysHandle:TryExit()
    end
  end
end
function s_CSM_TCS_TaskChangeSkin:OnGameSystemDeActiveStart(Param)
  if Param[1] ~= nil then
    if Param[1].EventType == self.ParentSubModule.SubModuleConfig.ChangeSkinType.ChangeSkin_Reset then
      _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin [%s] OnGameSystemDeActiveStart Data Clear.", tostring(Param[1].EventID))
      self.TaskChangeSkinRecord = nil
    end
  end
  self.ChangeSkinTimer_handler:Reset()
  _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin:OnGameSystemDeActiveStart")
  if self.GameplaySysHandle ~= nil then
    self.GameplaySysHandle:OnSystemDeActiveFinished()
  end
  self.ChangeSkinFlag = false
end
function s_CSM_TCS_TaskChangeSkin:OnTempTeamChange(teamInfo)
  _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin:OnTempTeamChange")
  if self.TaskChangeSkinRecord == nil then
    return
  end
  local record = self.TaskChangeSkinRecord.ChangePawnData
  if record == nil then
    return
  end
  if record[teamInfo.OldCharacterID] ~= nil then
    if record[teamInfo.NewCharacterID] == nil then
      record[teamInfo.NewCharacterID] = {
        PawnID = teamInfo.NewCharacterID,
        SkinIndex = record[teamInfo.OldCharacterID].SkinIndex,
      }
      if self.RoleManagerSubModule ~= nil then
        _SP.Logger.Log("s_CSM_TCS_TaskChangeSkin:OnTempTeamChange NewCharacter =%s", tostring(teamInfo.NewCharacterID))
        self.RoleManagerSubModule:ApplyCharacterSkin(teamInfo.NewCharacterID, record[teamInfo.OldCharacterID].SkinIndex)
      end
    end
  end
end
function s_CSM_TCS_TaskChangeSkin:GetPersistentID(persistentData)
  if persistentData == nil then
    return nil
  end
  if persistentData.TaskID == nil then
    return nil
  end
  if persistentData.Index == nil then
    return nil
  end
  if persistentData.TaskType == nil then
    return nil
  end
  return string.format("%d%02d%02d", math.floor(tonumber(persistentData.TaskID)), math.floor(tonumber(persistentData.TaskType)), math.floor(tonumber(persistentData.Index)))
end
function s_CSM_TCS_TaskChangeSkin:ParseParam(param)
  local pawnID = param >> 32
  local skinIndex = param & 4294967295
  if skinIndex == 4294967295 then
    skinIndex = -1
  end
  return pawnID, skinIndex
end
return s_CSM_TCS_TaskChangeSkin