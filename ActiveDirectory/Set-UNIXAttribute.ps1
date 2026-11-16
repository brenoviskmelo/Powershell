<#
.SYNOPSIS
    Consulta, altera ou limpa atributos UNIX de uma conta de usuário no Active Directory.

.DESCRIPTION
    Solicita a conta do usuário e exibe seus atributos UNIX atuais: uidNumber, gidNumber, loginShell e unixHomeDirectory.
    
    Em seguida, permite alterar esses atributos, limpá-los ou sair sem fazer alterações. Após uma alteração ou limpeza,
    consulta e exibe os valores atualizados.

    Atenção: 
        1. Para alterar ou limpar os atributos UNIX, é necessário ter permissões administrativas no Active Directory.
        2. Requer o módulo ActiveDirectory para PowerShell.

.VERSION
    1.0.0

.NOTES
    Autor : Breno Melo
    E-mail: bmmelo@hotmail.com

    Histórico de alterações:
        v1.0.0. (13/11/2026) - Criação do script.

    Para ver e alterar os atributos diretamente no Active Directory, siga os passos abaixo:
        1. Abra o console Usuários e Computadores do Active Directory (dsa.msc).
        2. No menu superior, clique em Exibir (View) e marque a opção Recursos Avançados (Advanced Features).
        3. Atenção: Navegue manualmente pelas pastas/UOs até encontrar o usuário ou grupo desejado. Não use a ferramenta de "Localizar/Busca" do topo, pois ela oculta a aba que precisamos.
        4. Clique com o botão direito no objeto do usuário e selecione Propriedades.
        5. Clique na aba Editor de Atributos (Attribute Editor).
        6. Role a lista ou filtre para localizar os campos UNIX desejados:
            • uidNumber (ID do Usuário)
            • gidNumber (ID do Grupo)
            • loginShell (Ex: /bin/bash)
#>

Write-Host "`nManutenção de Atributos UNIX/Active Directory" -ForegroundColor Cyan
Write-Host "-----------------------------------------------------------" -ForegroundColor Cyan

# Registra no arquivo de log eventos que são passados como parâmetro, com data e hora que ocorrem.
function Write-Log {
    param(
        [boolean]$datetimestamp = $true, # $true para incluir data e hora, $false para não incluir.
        [string]$message
    )
    
    if ($datetimestamp) {
        $currentDateTime = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        "$($currentDateTime) $($message)" | Out-File -Append -FilePath $logPathFile -Encoding utf8
    }
    else {
        "$($message)" | Out-File -Append -FilePath $logPathFile -Encoding utf8
    }
}

# Define caminho, nome do arquivo de log e cria pasta para os logs.
# ---------------------------------------------------------------------
try {
    $currentPath = $PSScriptRoot
    $logPath = Join-Path $currentPath "PSLog"
    $logFile = "Set-UNIXAttribute.log"
    $logPathFile = Join-Path $logPath $logFile

    # Cria a pasta de log, caso ela ainda não exista.
    if (-not (Test-Path $logPath -ErrorAction Stop)) {
        New-Item -ItemType Directory -Path $logPath -Force -ErrorAction Stop | Out-Null
    }
} 
catch {
    Write-Error "Erro ao criar pasta de log: $($_.Exception.Message)"
    
    $logPath = "C:\Temp"
    
    if (-not (Test-Path $logPath -ErrorAction Stop)) {
        New-Item -ItemType Directory -Path $logPath -Force -ErrorAction Stop | Out-Null
    }
    
    $logPathFile = Join-Path $logPath "Set-UNIXAttribute.log"

    Write-Log -message "Erro ao criar pasta de log $($logPathFile): $($_.Exception.Message)"
    Write-Log -message "Log de alterações será salvo em: $($logPathFile)"
}

# Verifica se o módulo ActiveDirectory está disponível.
# ---------------------------------------------------------------------
try {
    if (-not (Get-Module -ListAvailable -Name ActiveDirectory)) {
        Write-Error "O módulo ActiveDirectory não está disponível."
        return
    }
    else {
        import-Module ActiveDirectory -ErrorAction Stop
        Write-Host "Módulo ActiveDirectory importado com sucesso." -ForegroundColor Green
    }
} 
catch {
    $message = "Erro ao verificar o módulo ActiveDirectory: $($_.Exception.Message)"
    Write-Error $message
    Write-Log -message $message
    return
}

# Consulta conta do usuário e exibição dos atributos UNIX atuais.
# ---------------------------------------------------------------------
$inputUserAccount = (Read-Host "`nInforme conta do usuário para consultar os atributos UNIX").Trim().ToLower()

Try {
    $user = Get-ADUser -Identity $inputUserAccount -Properties uidNumber, gidNumber, loginShell, unixHomeDirectory -ErrorAction Stop

    if (-not $user) {
        Write-Host "Conta do usuário $($inputUserAccount) não encontrado no Active Directory." -ForegroundColor Red
        return
    }

    $message = "Atributos UNIX atuais da conta $($inputUserAccount):"
    Write-Host ""
    Write-Host $message -ForegroundColor Green
    Write-Log -message $message

    $user | Select-Object Name, uidNumber, gidNumber, loginShell, unixHomeDirectory

    # Registra os atributos UNIX atuais no arquivo de log sem data e hora.
    Write-Log -datetimestamp $false -message ($user | Select-Object Name, uidNumber, gidNumber, loginShell, unixHomeDirectory | Format-List | Out-String).Trim()
}
catch {
    $message = "Erro ao consultar a conta do usuário $($inputUserAccount): $($_.Exception.Message)"
    Write-Error $message
    Write-Log -message $message
    return
}

# Executa comandos ALTERAR/LIMPAR de acordo com a escolha do usuário.
# ---------------------------------------------------------------------
if ($user) {
Write-Host "Qual dessas opções deseja executar?
1. ALTERAR os atributos UNIX da conta do usuário
2. LIMPAR os atributos UNIX da conta do usuário
3. Sair
"

    $inputChoice = (Read-Host "Informe sua escolha (1-3)").Trim()

    $updateSuccess = $false

    Switch ($inputChoice) {

        "1" {
            Write-Host ""
            $newUidNumber  = (Read-Host "Digite o novo uidNumber (ID do Usuário)").Trim()
            $newGidNumber  = (Read-Host "Digite o novo gidNumber (ID do Grupo)").Trim()
            $newLoginShell = (Read-Host "Digite o novo loginShell (Ex: /bin/sh)").Trim()
            $newUnixHomeDirectory = (Read-Host "Digite o novo unixHomeDirectory (Ex: /home/usuario)").Trim()
            Write-Host ""

            # Valida se todos os campos foram preenchidos.
            if ([String]::IsNullOrWhiteSpace($newUidNumber) -or
                [String]::IsNullOrWhiteSpace($newGidNumber) -or
                [String]::IsNullOrWhiteSpace($newLoginShell) -or
                [String]::IsNullOrWhiteSpace($newUnixHomeDirectory)) {
                $message = "Todos os campos devem ser preenchidos. Nenhuma alteração foi feita.`n"
                Write-Host ""
                Write-Host $message -ForegroundColor Yellow
                Write-Log -message "Erro: $message"
                break
            }

            # Valida se os valores de uidNumber e gidNumber são numéricos.
            if ($newUidNumber -notmatch '\A[0-9]+\z' -or 
                $newGidNumber -notmatch '\A[0-9]+\z') {
                $message = "Os valores de uidNumber e gidNumber devem ser numéricos. Nenhuma alteração foi feita.`n"
                Write-Host ""
                Write-Host $message -ForegroundColor Yellow
                Write-Log -message "Erro: $message"
                break
                }

            Try {
                Set-ADUser `
                    -Identity $inputUserAccount `
                    -Replace @{
                        uidNumber=$newUidNumber;
                        gidNumber=$newGidNumber;
                        loginShell=$newLoginShell;
                        unixHomeDirectory=$newUnixHomeDirectory 
                    } `
                    -ErrorAction Stop

                $message = "Atributos UNIX atualizados com sucesso."
                Write-Host ""
                Write-Host $message -ForegroundColor Green
                Write-Log -message $message
                
                $updateSuccess = $true
            }
            catch {
                $message = "Erro ao atualizar os atributos UNIX: $($_.Exception.Message)"
                Write-Host ""
                Write-Error $message
                Write-Log -message $message
            }
        }

        "2" {
            try {
                Set-ADUser -Identity $inputUserAccount -Clear uidNumber, gidNumber, loginShell, unixHomeDirectory -ErrorAction Stop
                
                $message = "Atributos UNIX limpos com sucesso."
                Write-Host ""
                Write-Host $message -ForegroundColor Green
                Write-Log -message $message
                
                $updateSuccess = $true
            }
            catch {
                $message = "Erro ao limpar os atributos UNIX: $($_.Exception.Message)"
                Write-Host ""
                Write-Error $message
                Write-Log -message $message
            }
        }

        "3" {
            $message = "Nenhuma alteração foi feita nos atributos UNIX na conta do usuário $($inputUserAccount).`n"
            Write-Host ""
            Write-Host $message -ForegroundColor Yellow
            Write-Log -message $message
        }

        Default {
            $message = "Opção inválida. Nenhuma alteração foi feita.`n"
            Write-Host ""
            Write-Host $message -ForegroundColor Yellow
            Write-Log -message $message
        }
    }

    # Exibe os atributos UNIX atualizados ou limpos.
    if ($updateSuccess) {
        try {
            $user = Get-ADUser -Identity $inputUserAccount -Properties uidNumber, gidNumber, loginShell, unixHomeDirectory -ErrorAction Stop
            $user | Select-Object Name, uidNumber, gidNumber, loginShell, unixHomeDirectory
            Write-Host "Log de alterações salvo em: $($logPathFile)`n" -ForegroundColor DarkGray

            # Registra os atributos UNIX atuais no arquivo de log sem data e hora.
            Write-Log -datetimestamp $false -message ($user | Select-Object Name, uidNumber, gidNumber, loginShell, unixHomeDirectory | Format-List | Out-String).Trim()
        }
        catch {
            $message = "Erro ao consultar a conta do usuário $($inputUserAccount) após alteração: $($_.Exception.Message)"
            Write-Host ""
            Write-Error $message
            Write-Log -message $message
        }   
    }
}