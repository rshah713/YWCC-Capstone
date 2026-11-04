<cfinclude template="templates/auth_wall.cfm">

<cfscript>
    if(!structKeyExists(url, "jitsi_room_name")) {
        abort;
    }

    res = queryExecute( //grab doctor + patient + meeting metadata for upcoming meeting given session.role and session.user_id
        "SELECT TOP (1) a.*,
            d.first_name AS doctor_first_name, d.last_name AS doctor_last_name,
            d.email AS doctor_email,
            p.first_name AS patient_first_name, p.last_name AS patient_last_name,
            p.email AS patient_email, p.date_of_birth AS patient_date_of_birth
        FROM [appointment] AS a
        INNER JOIN [user] AS d ON d.user_id = a.doctor_user_id
        INNER JOIN [user] AS p ON p.user_id = a.patient_user_id
        WHERE a.jitsi_room_name = :roomName
            AND (a.#session.role#_user_id = :userId)
            AND (GETDATE() < a.end_dtz)
        ORDER BY a.start_dtz ASC",
        {
            roomName: { cfsqltype: "cf_sql_varchar", value: url.jitsi_room_name },
            userId: { cfsqltype: "cf_sql_bigint", value: session.user_id }
        },
        {
            datasource: application.datasourceName
        }
    );

    if(!res.recordCount()) {
        writeOutput("<h1>No meetings on the schedule for you right now!</h1>");
        abort;
    }

    isDoctor = session.role == "doctor";

    doctorName = "Dr. " & res.doctor_first_name & " " & res.doctor_last_name;
    patientName = res.patient_first_name & " " & res.patient_last_name;
    displayName = isDoctor ? doctorName : patientName;
    
    email = isDoctor ? res.doctor_email : res.patient_email;
    canJoin = now() >= dateAdd("n", -15, res.start_dtz);
    domain = application.jitsiHost;

    if(canJoin) {
        timeUtils = new jwtcfml.models.encodingUtils();
        payload = {
            iss: "medmanage",
            aud: "jitsi",
            sub: "meet.jitsi",
            room: res.jitsi_room_name,
            exp: int(timeUtils.convertDateToUnixTimestamp(res.end_dtz)), //res.end_dtz implicitly converts to a string when encoded and decoded
            context: {
                user: {
                    id: toString(isDoctor ? res.doctor_user_id : res.patient_user_id), //jitsi expects type(this, name, & email) = str
                    name: displayName,
                    email: email,
                    moderator: isDoctor
                }
            }
        };

        // jwt passed to frontend application runtime for jitsi to decode and authorize
        token = application.jwtInstance.encode(payload, application.jwtSecretKey, "HS256");
        
        options = {
            roomName: res.jitsi_room_name,
            jwt: token,
            width: 700,
            height: 700,
            lang: "en",
            userInfo: {
                displayName: displayName,
                email: email
            },
            configOverwrite: {
                subject: res.meeting_title
            }
        };
    }
</cfscript>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="templates/sharedHTMLHead.cfm">
        <cfif canJoin>
            <!---include jitsi uiframe sdk--->
            <cfoutput><script src="https://#domain#/external_api.js"></script></cfoutput>
        </cfif>
    </head>

    <body>
        <cfinclude template="templates/navbar.cfm">

        <cfif canJoin>
            <div id="iframe-container"></div>
            <cfoutput>
                <script>
                    const meetingOpts = #serializeJSON(options)#;
                    meetingOpts.parentNode = document.getElementById("iframe-container");
                    const api = new JitsiMeetExternalAPI("#domain#", meetingOpts);
                </script>
            </cfoutput>
        <cfelseif now() LT res.end_dtz>
            <p>You can join this meeting 15 minutes before the appointment starts.</p>
        </cfif>
    </body>
</html>
