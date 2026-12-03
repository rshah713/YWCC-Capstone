<!--- Auth: redirect unsigned-in visitors to sign-in --->
<cfinclude template="../templates/auth_wall.cfm">

<cfscript>
    if (session.role NEQ "doctor") {
        location(url="/" & application.authSuccessRedirect, addToken=false);
    }

    patientName = "";
    patientId = "";

    //submission logic
    hasAllData = true;
    params = ["patient_input", "start_time", "end_time"];


    if(cgi.request_method == "POST") {
        for(param in params) {
            if(!structKeyExists(form, param)) {
                hasAllData = false;
            }
        }

        if(!hasAllData) {
            location(url="?error=#urlEncodedFormat('please fill out all fields!')#", addtoken=false);
        }

        //parse patient_input -> [user_id, first_name, last_name]
        partial_id = reMatch("\([0-9]+\)", form.patient_input); // (user_id)
        if(!arrayLen(partial_id)) {
            location(url="?error=#urlEncodedFormat('user not recognized, please try again')#", addtoken=false);
        }
        prop_user_id = reReplace(partial_id[1], "[()]", "", "all"); //all includes whole text for replacement
        res = queryExecute(
            "SELECT TOP (1) user_id from [patient]
            WHERE user_id = :uid
            ",
            {
                uid: { cfsqltype = "cf_sql_bigint", value = prop_user_id }
            },
            {
                datasource = application.datasourceName
            }
        );

        if(res.recordCount() == 0) {
            location(url="?error=#urlEncodedFormat('user not recognized, please try again')#", addtoken=false );
        }

        // >= also blocks a meeting that starts and ends at the same time (0 minutes)
        if(form.start_time >= form.end_time || form.start_time < now()) {
            location(url="?error=#urlEncodedFormat('dates cannot be in the past, end must be later than start')#", addtoken=false );
        }

        if(res.user_id == session.user_id) {
            location(url="?error=#urlEncodedFormat('You cannot schedule a meeting with yourself!')#", addtoken=false );
        }

        doctorCollision = queryExecute(
            "SELECT TOP (1) appointment_id FROM [appointment]
            WHERE doctor_user_id = :doctorUserId
                AND start_dtz < :endTime
                AND end_dtz > :startTime",
            {
                doctorUserId: { cfsqltype: "cf_sql_bigint", value: session.user_id },
                startTime: { cfsqltype: "cf_sql_timestamp", value: form.start_time },
                endTime: { cfsqltype: "cf_sql_timestamp", value: form.end_time }
            },
            {
                datasource: application.datasourceName
            }
        );

        if(doctorCollision.recordCount()) {
            location(url="?error=#urlEncodedFormat('You already have an appointment during that time!')#", addtoken=false);
        }

        patientCollision = queryExecute(
            "SELECT TOP (1) appointment_id FROM [appointment]
            WHERE patient_user_id = :patientUserId
                AND start_dtz < :endTime
                AND end_dtz > :startTime",
            {
                patientUserId: { cfsqltype: "cf_sql_bigint", value: res.user_id },
                startTime: { cfsqltype: "cf_sql_timestamp", value: form.start_time },
                endTime: { cfsqltype: "cf_sql_timestamp", value: form.end_time }
            },
            {
                datasource: application.datasourceName
            }
        );

        if(patientCollision.recordCount()) {
            location(url="?error=#urlEncodedFormat('This patient already has an appointment during that time!')#", addtoken=false);
        }

        //create the meeting
        roomName = createUUID();
        queryExecute(
            "INSERT INTO [appointment]
                (jitsi_room_name, doctor_user_id, patient_user_id, meeting_title, start_dtz, end_dtz)
            VALUES
                (:roomName, :doctorUserId, :patientUserId, :meetingTitle, :startTime, :endTime)",
            {
                roomName: { cfsqltype: "cf_sql_varchar", value: roomName },
                doctorUserId: { cfsqltype: "cf_sql_bigint", value: session.user_id },
                patientUserId: { cfsqltype: "cf_sql_bigint", value: res.user_id },
                meetingTitle: { cfsqltype: "cf_sql_varchar", value: form.meeting_title },
                startTime: { cfsqltype: "cf_sql_timestamp", value: form.start_time },
                endTime: { cfsqltype: "cf_sql_timestamp", value: form.end_time }
            },
            {
                datasource: application.datasourceName
            }
        );

        location(url="?success=#urlEncodedFormat('Appointment scheduled successfully')#", addtoken=false );

    }
</cfscript>


<cfif structKeyExists(url, "patient_user_id") AND isValid("integer", url.patient_user_id)>
    <cfquery name="patient" datasource="medical_management_app">
        SELECT u.user_id, u.first_name, u.last_name
        FROM patient p
        INNER JOIN [user] u ON u.user_id = p.user_id
        WHERE u.user_id = <cfqueryparam value="#url.patient_user_id#" cfsqltype="cf_sql_bigint">
    </cfquery>
    <cfif patient.recordCount>
        <cfset patientName = patient.first_name & " " & patient.last_name>
        <cfset patientId = patient.user_id>
    </cfif>
</cfif>


<cfquery name="patients">
    SELECT 
        u.first_name,
        u.last_name,
        u.user_id
    FROM [user] as u
    INNER JOIN [patient] p on p.user_id = u.user_id
</cfquery>

<!DOCTYPE html>
<html>
    <head>
        <cfinclude template="../templates/sharedHTMLHead.cfm">
        <title>Patient Meeting Scheduler</title>
    </head>
    <body>

        <cfinclude template="../templates/navbar.cfm">


        <cfoutput>
            <div class="form-stack">
            <cfif structKeyExists(url, "error")>
                <p class="error">#encodeForHTML(url.error)#</p>
            </cfif>
            <cfif structKeyExists(url, "success")>
                <p class="notice">#encodeForHTML(url.success)#</p>
            </cfif>
                <datalist id="patientNames">
                    <cfloop query="patients">
                        <option value="(#patients.user_id#) #patients.first_name# #patients.last_name#">
                    </cfloop>
                </datalist>

                <h1>Schedule a meeting</h1>
                <p class="muted">Pick a patient and a time. You'll get a chance to review it before it's saved.</p>
                <form id="scheduleForm" action="?submit" method="POST" data-confirm="Schedule this appointment?" data-confirm-ok="Schedule">
                    <label for="patient_input">Patient name or ID</label>
                    
                    <cfif patientName != "">
                        <input name="patient_input" id="patient_input" type="text" list="patientNames" data-summary="Patient" value="(#patientId#) #patientName#" required>
                    <cfelse> 
                        <input name="patient_input" id="patient_input" type="text" list="patientNames" data-summary="Patient" required>
                    </cfif>

                    <label for="meeting_title">Meeting title</label>
                    <input type="text" id="meeting_title" name="meeting_title" data-summary="Title" required>

                    <label for="start_time">Start time</label>
                    <input type="datetime-local" id="start_time" name="start_time" data-summary="Starts" value="#application.formatUserDateTime(now(), "yyyy-MM-dd'T'HH:nn")#" required>

                    <label for="end_time">End time</label>
                    <input type="datetime-local" id="end_time" name="end_time" data-summary="Ends" value="#application.formatUserDateTime(dateAdd('n', 30, now()), "yyyy-MM-dd'T'HH:nn")#" required>

                    <p><input type="submit" value="Schedule appointment"></p>
                </form>

                <a href="/doctor/patient-search.cfm">Back to Patient Search</a>
            </div>
        </cfoutput>
        <script>
            document.getElementById("scheduleForm").addEventListener("formdata", function (event) {
                ["start_time", "end_time"].forEach(function (name) {
                    event.formData.set(name, new Date(event.formData.get(name)).toISOString());
                });
            });
        </script>

    </body>
</html>
