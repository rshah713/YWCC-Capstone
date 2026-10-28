<cfscript>
role = "";

if (structKeyExists(cookie, "authToken") && len(cookie.authToken)) {
    tokenPayload = application.jwtInstance.decode(
        cookie.authToken,
        application.jwtSecretKey,
        ["HS256"],
        { iss: application.hostName } // struct requiring vals from decode to be equal to vals from here
    );

    if (
        structKeyExists(tokenPayload, "role") &&
        listFind("doctor,patient", tokenPayload.role)
    ) {
        role = tokenPayload.role;
    }
}

</cfscript>

<cfoutput>
    <h1>Placeholder dash for #role# until we get the calendar page</h1>
</cfoutput>
